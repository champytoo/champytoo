## The original's own pages with a message or with a question.

import std/options
import ../io/texts
import ../ui/[display, page]
import computer, guest_memory, layout, photos, processor

type Buttons = enum
  yesOrNoLater = -2 ## the page is shown, but not waited for
  doneAmongOthers = -1 ## the page is not over yet
  pleaseWait = 0, onlyDone = 1, yesOrNo = 2

const
  messagePage = 0x7972C'u32
  linePage = 0x797B0'u32 ## the same with a single line in larger letters
  pageWithoutTeam = 0x154A4'u32
  linePageWithoutTeam = 0x156F4'u32
  competitionPage = 0x31E48'u32
  competitionLinePage = 0x31E94'u32
  headingPlace = textPlace
  titlePlace = messagePlace
  wordsPlace = messagePlace + 0x100
  nothingPlace = messagePlace + 0x5FF ## for an empty text
  mostHeadingLetters = 0x4F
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

proc putHeading(memory: GuestMemory; heading: string) =
  ## The same for what stands in the place of the name of a team.
  let bytes = heading.encode
  if bytes.len > mostHeadingLetters: raise newException(ValueError, "too long: " & heading)
  memory.writeBytes(headingPlace, bytes & "\0")

proc open(computer: Computer; message: Message; buttons: Buttons): bool =
  ## Show a message, and return whether the answer is yes.
  if message.photo != Photo(): computer.openPage(message.photo)
  computer.memory.putTexts(message.title, message.text)
  let hasTeam = message.heading == "" and message.competition.isNone
  let isLine = message.isLine or message.heading == "" and message.title == ""
  let (page, subject) =
    if message.competition.isSome:
      ((if isLine: competitionLinePage else: competitionPage), int(message.competition.get))
    elif hasTeam: ((if isLine: linePage else: messagePage), int(message.team))
    else: ((if isLine: linePageWithoutTeam else: pageWithoutTeam), int(headingPlace))
  if message.heading != "": computer.memory.putHeading(message.heading)
  let answer = computer.call(page, {eax: subject, edx: int(titlePlace), ebx: int(wordsPlace),
                                    ecx: ord(buttons)})
  (answer and 0xFF) != 0

proc showMessage*(computer: Computer; message: Message) =
  ## Show a message until the player has read it.
  discard computer.open(message, onlyDone)

proc beginMessage*(computer: Computer; message: Message) =
  ## Show a message on a page that gets more buttons.
  discard computer.open(message, doneAmongOthers)

proc showBusy*(computer: Computer; message: Message) =
  ## Show what is being done, and go on at once.
  discard computer.open(message, pleaseWait)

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
