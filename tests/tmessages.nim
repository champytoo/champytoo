## The pages with a message and with a question, against the original's.

import std/options
import host/[layout, message_bridge, processor]
import original_saves/original_memory
import pairs, player, states, suites

const
  yesControl = 1
  (headingAt, titleAt, textAt) = (messagePlace, messagePlace + 0x100, messagePlace + 0x200)
  colorsAt = [0xA3AF98'u32.listed, 0xA3AF96'u32.listed]
  longText = "This text is about as long as the longest ones of the game, so that it needs " &
             "several rows of a page. >Is this a paragraph of its own ? Yes, it is !  >And another."
  allAnswers = [0, 1, 2, -2] ## for the last, the original waits elsewhere

proc write(memory: OriginalMemory; title, text: string) =
  for (place, words) in [(headingAt, "Heading"), (titleAt, title), (textAt, text)]:
    memory.writeBytes(place, words & "\0")
  memory.write(colorsAt[0], 0x81'u16)
  memory.write(colorsAt[1], 0x88'u16)

proc open(pair: Pair; listing: Address; answers: int; where: string): bool =
  ## Whether the page has already closed.
  pair.begin(listing, {eax: int(headingAt), edx: int(titleAt), ebx: int(textAt), ecx: answers},
             where).isSome

proc compare(state: State; listing: Address; title, text: string; answers: int) =
  let where = title & ", " & $answers
  var pair = newPair(state, proc (memory: OriginalMemory) = memory.write(title, text))
  pair.ignoresAnswers = answers notin [1, 2] # nobody has given one
  let isClosed = pair.open(listing, answers, where)
  check isClosed == (answers notin [1, 2])
  if answers == 1: check pair.press(doneControl, where).isSome
  elif answers == 2: check pair.press(yesControl, where).isSome
  if answers notin [1, 2]: pair.comparePages(where)
  pair.compareEverything

suite "messages":
  test "of the original are told on the port's page":
    for answers in allAnswers:
      compare(mainMenu, messageAt, "Title", longText, answers)
      compare(mainMenu, messageAt, "", longText, answers)
      compare(mainMenu, lineAt, "Title", "A line", answers)
      compare(created, lineAt, "", "A line", answers)
