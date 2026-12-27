## The original's own pages with a message, with a question, or for typing a text.

import ../io/texts
import ../ui/display
import computer, guest_memory, layout, processor

type Buttons = enum
  yesOrNoLater = -2 ## the page is shown, but not waited for
  onlyDone = 1, yesOrNo = 2

const
  messagePage = 0x7972C'u32
  linePage = 0x797B0'u32 ## the same with a single line in larger letters
  pageWithoutTeam = 0x154A4'u32
  typingPage = 0x1482C'u32
  titlePlace = messagePlace
  wordsPlace = messagePlace + 0x100
  nothingPlace = messagePlace + 0x5FF ## for an empty text
  mostTitleLetters = 0xFF
  mostWordLetters = 0x4FE

proc putTexts(memory: GuestMemory; title, words: string) =
  ## Leave the texts of a page for the original.
  let (titleBytes, wordBytes) = (title.encode, words.encode)
  if titleBytes.len > mostTitleLetters or wordBytes.len > mostWordLetters:
    raise newException(ValueError, "too long for a message: " & title & " " & words)
  memory.writeBytes(titlePlace, titleBytes & "\0")
  memory.writeBytes(wordsPlace, wordBytes & "\0")
  memory.writeBytes(nothingPlace, "\0")

proc open(computer: Computer; message: Message; buttons: Buttons): bool =
  ## Show a message, and return whether the answer is yes.
  computer.memory.putTexts(message.title, message.text)
  let page = if message.title == "": linePage else: messagePage
  let answer = computer.call(page, {eax: int(message.team), edx: int(titlePlace),
                                    ebx: int(wordsPlace), ecx: ord(buttons)})
  (answer and 0xFF) != 0

proc showMessage*(computer: Computer; message: Message) =
  ## Show a message until the player has read it.
  discard computer.open(message, onlyDone)

proc askYesOrNo*(computer: Computer; question: Message): bool =
  ## Ask a question; true for yes.
  computer.open(question, yesOrNo)

proc showQuestion*(computer: Computer; question: Message) =
  ## Show the same, but go on at once.
  discard computer.open(question, yesOrNoLater)

proc showNotice*(computer: Computer; title, text: string) =
  ## Show a message that no team is behind.
  computer.memory.putTexts(title, text)
  computer.call(pageWithoutTeam, {eax: int(titlePlace), edx: int(nothingPlace),
                                  ebx: int(wordsPlace), ecx: ord(onlyDone)})

proc letType*(computer: Computer; title, prompt: string; mostLetters: int): string =
  ## Let the player type a text of up to so many letters.
  computer.memory.putTexts(title, prompt)
  let typed = computer.call(typingPage, {eax: int(titlePlace), edx: int(wordsPlace),
                                         ebx: mostLetters, ecx: 0}, int(nothingPlace))
  computer.memory.readText(cast[Address](typed)).decode
