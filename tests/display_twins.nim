## Two displays for the same game: the host's, on which the original draws and finds what is
## clicked, and the port's own. Both get the same pages and the same input, and have to show the
## same picture and give the same answers.

import std/[deques, importutils, options, strutils, times]
import app/[clickables, exchange, hands, photos, pixel_canvas, window_display]
import host/[computer, controls, disk, graphics_card, input, processor, original_fonts]
import host/photos as host_photos
import sim/[games, random]
import ui/[bars, display, draw_commands, letters]
import ui/page except Picture
import host_desk, pixel_search, scripts, display_twin_state
export display_twin_state

const photoSeed = 5'u32

privateAccess(WindowDisplay) # for what it has not looked at yet

proc askAgain(twin: Twin): Option[int] =
  let question = twin.questions[^1]
  if question.patience.isSome: twin.window.askFor(question.patience)
  else: some(twin.window.ask(question.ignored))

proc lostEnter(twin: Twin; answer: Option[int]): bool =
  ## The original looks for the Enter key when it begins to ask, and throws all keys away when it
  ## ends: one that comes between is lost. The port hears of each.
  result = twin.enterCount > 0 and answer != some(doneTarget) and
    twin.questions[^1].answer == some(doneTarget)
  if result: dec twin.enterCount

proc askToo(twin: Twin) =
  ## Ask the port's display what the original's is being asked, if it was not yet.
  if twin.questions.len == 0 or twin.questions[^1].isAsked: return
  twin.questions[^1].isAsked = true
  twin.handOn
  let answer = twin.askAgain
  twin.questions[^1].answer = answer

template answerBoth(twin: Twin; question: Question; asking: untyped): untyped =
  ## Ask the original, and compare with what the port's display answers.
  twin.knowState
  twin.questions.add question
  twin.enterCount = 0
  var answer: Option[int]
  try:
    answer = asking
    twin.askToo
    while twin.lostEnter(answer): twin.questions[^1].answer = twin.askAgain
    let other = twin.questions[^1].answer
    expect(answer == other, "answers ", other, ", not ", answer)
    if answer.isNone or not twin.host.isDraggable(answer.get): # or its outline is on the page
      twin.comparePage("a page after an answer", twin.findControl(answer))
  finally: twin.questions.setLen(twin.questions.len - 1)
  answer

template showBoth(twin: Twin; shown: Photo; hostShow, windowShow: untyped) =
  ## Begin a page on both. If a click has opened it, the page before was asked for that. If not, a
  ## test has called for it, and nobody has answered.
  twin.handOn
  if twin.questions.len > 0 and twin.questions[^1].isPressed: twin.askToo
  twin.listen
  twin.dropInput
  twin.knowState
  hostShow
  twin.takePhoto
  windowShow
  let photo = string(twin.computer.memory.keepPhoto)
  expect(cmpIgnoreCase(photo, twin.window.photos.current) == 0, "has the photo ",
         twin.window.photos.current, ", not ", photo)

proc askInVain(twin: Twin) =
  ## Let the port's display do what it can while a button is still held.
  twin.handOn
  try: expect(false, "answers ", twin.window.ask, " before the button is let go")
  except ScriptOver: discard

proc compareHeld*(twin: Twin) =
  ## Compare how a button looks that is held now. After this the port's display is of no more use.
  twin.askInVain
  twin.comparePage("a button that is held")

proc compareDragged*(twin: Twin) =
  ## Compare the outline of what is dragged now. Its dashes move by chance, but between the same
  ## corners. After this the port's display is of no more use.
  twin.askInVain
  twin.window.finish
  for command in twin.exchange.takeDrawings: twin.canvas.carryOut(command)
  let (screen, computer) = (new Picture, twin.computer)
  computer.card.copyPicture(computer.memory, screen[])
  let page = twin.canvas.pictures[hiddenPage][]
  let mouse = computer.input.mouse
  let expected = findOutline(screen[], page, mouse)
  let outline = findOutline(twin.canvas.pictures[shownScreen][], page, mouse)
  expect(expected.len > 0 and outline.len > 0, "has no outline")
  expect(outline.corners == expected.corners, "has an outline at ", outline.corners, ", not ",
         expected.corners)

method show(twin: Twin; page: Page) =
  twin.showBoth(page.photo, twin.host.show(page), twin.window.show(page))
  twin.comparePage("a page")
  inc twin.pageCount

method change(twin: Twin; page: Page) =
  twin.host.change(page)
  twin.window.change(page)
  twin.comparePage("a change")
  inc twin.changeCount

method addNote(twin: Twin; page: Page; area: Area) =
  let isOnSamePage = twin.hasSamePage # and not on one that the original has drawn by itself
  twin.host.addNote(page, area)
  twin.window.addNote(page, area)
  if not isOnSamePage: return
  twin.comparePage("a note")
  inc twin.noteCount

method forget(twin: Twin; number: int) =
  for display in [twin.host, twin.window]: display.forget(number)

method finish(twin: Twin) = twin.host.finish

method ask(twin: Twin; ignored: Option[int]): int =
  twin.answerBoth(Question(ignored: ignored), some(twin.host.ask(ignored))).get

method askFor(twin: Twin; patience: Option[Duration]): Option[int] =
  twin.answerBoth(Question(patience: patience), twin.host.askFor(patience))

method look(twin: Twin): Option[int] =
  ## What the player does may come after the original has looked. Then it is for the next time.
  let pressCount = twin.pressCount
  result = twin.host.look
  twin.handOn
  if result.isNone and twin.computer.input.mouse.buttons != {}: return
  let hasMoved = not twin.script.isOver
  var other = twin.window.look
  while other != result and not (twin.script.isOver and twin.window.hands.isIdle):
    other = twin.window.look
  if hasMoved and twin.pressCount == pressCount: return
  expect(other == result, "sees ", other, ", not ", result)

method askWhereDropped(twin: Twin; ranges: DragRanges): Option[int] =
  result = twin.host.askWhereDropped(ranges)
  twin.handOn
  let other = twin.window.askWhereDropped(ranges)
  expect(other == result, "has something dropped on ", other, ", not ", result)

method isDraggable(twin: Twin; number: int): bool =
  result = twin.host.isDraggable(number)
  expect(result == twin.window.isDraggable(number), "drags or not ", number)

method letPlayersOpen(twin: Twin; canOpen: bool) =
  for display in [twin.host, twin.window]: display.letPlayersOpen(canOpen)

method letClubsOpen(twin: Twin; canOpen: bool) =
  for display in [twin.host, twin.window]: display.letClubsOpen(canOpen)

method wasRightButton(twin: Twin): bool =
  result = twin.host.wasRightButton
  expect(result == twin.window.wasRightButton, "knows another button")

method wasLeftHalf(twin: Twin): bool =
  result = twin.host.wasLeftHalf
  expect(result == twin.window.wasLeftHalf, "knows another half")

method waitForRelease(twin: Twin) =
  twin.host.waitForRelease
  twin.handOn
  twin.window.waitForRelease

method isPressed(twin: Twin): bool =
  ## The original only looks at this moment. The port also hears of a click that is over already.
  result = twin.host.isPressed
  twin.handOn
  if result: expect(twin.window.isPressed, "is not pressed")
  elif twin.script.isOver and twin.window.hands.held == {}:
    expect(not twin.window.isPressed, "is pressed")
  elif twin.computer.input.mouse.buttons == {}: twin.dropInput

method pressedKey(twin: Twin): Option[char] =
  ## A test can press a key when the original has just found none. The port hears of it next time.
  result = twin.host.pressedKey
  if result.isSome: twin.handOn
  let other = twin.window.pressedKey
  expect(result == other, "has the key ", other, ", not ", result)

method time(twin: Twin): Duration = twin.host.time

method letPass(twin: Twin; time: Duration) = twin.host.letPass(time)

method address(twin: Twin; message: Message; answers: Answers): Letter =
  twin.host.address(message, answers)

method isTold(twin: Twin; message: Message): bool = twin.host.isTold(message)

method askForKey(twin: Twin; typed: string): TypedKey =
  result = twin.host.askForKey(typed)
  twin.handOn
  let other = twin.window.askForKey(typed)
  expect(result.kind == other.kind and (result.kind != addsLetter or result.letter == other.letter),
         "takes a key for ", other, ", not ", result)

method showPhoto(twin: Twin; photo: Photo; longest: Duration) =
  twin.showBoth(photo, twin.host.showPhoto(photo, longest), twin.window.showPhoto(photo, longest))
  twin.comparePage("a photo")

proc newTwin(computer: Computer; host: Display): Twin =
  let (script, exchange, files) = (newScript(), newExchange(), computer.disk.game)
  let photos = newPhotos(files, Random(state: photoSeed))
  result = Twin(computer: computer, host: host, script: script, exchange: exchange,
                lettering: host.lettering, canvas: newPixelCanvas(files.readOriginalFonts),
                window: newWindowDisplay(exchange, script, photos, host.lettering,
                                         HostDesk(computer: computer)),
                lastMouse: restingMouse())

proc watchWithTwin*(prepare: proc (twin: Twin) {.gcsafe.} = nil): Watch =
  ## For the options of a computer: a second display for all that the port shows on it.
  let twin = new Twin
  result = proc (computer: Computer; display: Display): Display =
    if twin.computer == nil:
      twin[] = computer.newTwin(display)[]
      if prepare != nil: prepare(twin)
    twin
