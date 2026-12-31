## Two displays for the same game: the original's own, and ChampyToo's, which has to look the same.

import std/[deques, importutils, options, sequtils, strutils, times]
import own_display, pixel_canvas
import ../host/[addresses, computer, devices, drawing, processor]
import app/[clickables, exchange, hands, photos, player_input, shown_game, window_display]
import original_saves/[fact_reader, original_memory, world_reader]
import sim/[games, random]
import ui/[controls, display, draw_commands, messages, page_parts, pictures]
import ../host/page_display as host_photos
import ui/page except Picture

# --- Pixel search ---
# Find where pictures differ.

const
  pictureSize* = pictureWidth * pictureHeight
  mostLeft = 63 ## pixels of one photo that the original begins the next one with

func findShift*(photo, clean: openArray[uint8]): Option[int] =
  ## By how many pixels a photo is moved to the right, if it is the same but for that.
  for shift in 0 .. mostLeft:
    if equalMem(addr photo[shift], addr clean[0], pictureSize - shift): return some(shift)
  none(int)

func findOutline*(screen, page: Picture; pointer: MouseState): seq[(int, int)] =
  ## Where the screen has what is not on the page, but for the pointer.
  result = @[]
  for i, color in screen:
    let (x, y) = (i mod pictureWidth, i div pictureWidth)
    let isPointer = x in pointer.x ..< pointer.x + pointerSize and
      y in pointer.y ..< pointer.y + pointerSize
    if color != page[i] and not isPointer: result.add (x, y)

func corners*(places: seq[(int, int)]): array[4, int] =
  ## The left, top, right and bottom end of these places.
  let (xs, ys) = (places.mapIt(it[0]), places.mapIt(it[1]))
  [xs.min, ys.min, xs.max, ys.max]

# --- Shown original ---
# What ChampyToo's display has to know of the game, from the original's memory. Pages that a click
# on a name opens are not opened here: for tests the host's display has done that already.

type ShownOriginal* = ref object of ShownGame
  computer*: Computer

method today(shown: ShownOriginal): Option[Date] =
  var game: Game
  shown.computer.memory.readFacts(game)
  game.today

method isUnattended(shown: ShownOriginal): bool =
  let memory = shown.computer.memory
  memory.read(settingUpAt, uint8) == 0 and memory.read(isMenuOpenAt, uint8) == 0 and
    (shown.computer.call(countLedTeamsAt, {eax: -1, edx: -1, ebx: 0}) and 0xFFFF) == 0

method openClub(shown: ShownOriginal; club: ClubId): bool = true

# --- Display twin state ---
# What is known of the two displays, and how their pictures are compared.

type
  Question* = object
    ## One that the host's display has not answered yet. A page that it opens by itself meanwhile is
    ## shown in the middle of it.
    ignored*: Option[int]
    patience*: Option[Duration]
    isPressed*: bool ## was there a click since?
    isAsked*: bool ## the other display has been asked too
    answer*: Option[int] ## what it says
  Twin* = ref object of Display
    computer*: Computer
    host*: Display
    window*: WindowDisplay
    script*: Script
    exchange*: Exchange
    canvas*: PixelCanvas
    onCommand*: Report ## for whoever wants to paint the same
    pageCount*, changeCount*, noteCount*: int ## how many were compared
    lastMouse*: MouseState ## that the original had when somebody last looked
    keyCount*: int ## that waited for it then
    questions*: seq[Question]
    pressCount*: int ## how often a button was pressed or the mouse moved with it
    enterCount*: int ## how often the Enter key was pressed during a question
    listener*: Step ## to what the original asks for
  DifferentDisplay* = object of CatchableError

const
  photoAt = 0xA92702'u32.listed + 6 ## behind its size

privateAccess(Input) # for its keys
privateAccess(Photos) # for the picture that it has loaded
privateAccess(WindowDisplay) # for what it has not looked at yet

proc expect*(isRight: bool; words: varargs[string, `$`]) =
  if not isRight: raise newException(DifferentDisplay, "ChampyToo's display: " & words.join)

func isOnRim(control: Control; x, y: int): bool =
  ## Is it one of the pixels that make a box look raised?
  const rim = 3
  func has(control: Control; x, y, inside: int): bool =
    x in control.x + inside ..< control.x + control.width - inside and
      y in control.y + inside ..< control.y + control.height - inside
  control.has(x, y, 0) and not control.has(x, y, rim)

proc findControl*(twin: Twin; number: Option[int]): Option[Control] =
  for control in twin.window.clickables.listControls(twin.window.openPages):
    if some(control.number) == number: return some(control)
  none(Control)

proc catchUp(twin: Twin) =
  ## Paint what ChampyToo's display has drawn.
  twin.window.finish
  for command in twin.exchange.takeDrawings:
    twin.canvas.carryOut(command)
    if twin.onCommand != nil: twin.onCommand(command)

proc hasSamePage*(twin: Twin): bool =
  ## Have both drawn the page that is there? Some the original draws by itself.
  twin.catchUp
  equalMem(twin.computer.memory.view(pagePixelsAt, pictureSize, uint8),
           addr twin.canvas.pictures[hiddenPage][], pictureSize)

proc comparePage*(twin: Twin; where: string; pressed = none(Control)) =
  ## The page that both have drawn has to be the same, with the same colors. When a button was
  ## `pressed`, the original has drawn its edges anew, over what else may be there.
  twin.catchUp
  let page = twin.computer.memory.view(pagePixelsAt, pictureSize, uint8)
  let copy = twin.canvas.pictures[hiddenPage]
  if not equalMem(page, addr copy[], pictureSize):
    for i in 0 ..< pictureSize:
      let (x, y) = (i mod pictureWidth, i div pictureWidth)
      let isSpared = pressed.isSome and pressed.get.isOnRim(x, y)
      expect(page[i] == copy[i] or isSpared, where, " differs at ", x, ",", y, ": ", copy[i],
             ", not ", page[i])
  var levels: PaletteLevels
  copyMem(addr levels, twin.computer.memory.place(levelsAt, sizeof(levels)), sizeof(levels))
  for i, color in levels.toPalette:
    expect(color == twin.canvas.palette[i], where, " has another color ", i, ": ",
           twin.canvas.palette[i], ", not ", color)

proc handOn*(twin: Twin) =
  ## Let ChampyToo's display know of every step of the mouse and each key that the original gets.
  template input: untyped = twin.computer.input
  if input.mouse != twin.lastMouse:
    twin.lastMouse = input.mouse
    twin.script.move(input.mouse)
    if input.mouse.buttons != {}:
      inc twin.pressCount
      if twin.questions.len > 0: twin.questions[^1].isPressed = true
  for i in twin.keyCount ..< input.keys.len:
    twin.script.press(input.keys[i].toKeyCode)
    if input.keys[i] == enterKey.toBios: inc twin.enterCount
  twin.keyCount = input.keys.len

proc listen*(twin: Twin) =
  ## Look at the input of the original each time that it asks for some. Tests replace who gives it.
  let computer = twin.computer
  if computer.onRequest == twin.listener and twin.listener != nil: return
  let giveInput = computer.onRequest
  let watcher {.cursor.} = twin # or the two would keep each other in memory
  twin.listener = proc (computer: Computer) =
    watcher.handOn # before the next step
    if giveInput != nil: giveInput(computer)
  computer.onRequest = twin.listener

proc dropInput*(twin: Twin) =
  ## What was clicked before a page is of no interest on it.
  twin.handOn
  twin.window.hands.wait(some(DurationZero))
  while twin.window.hands.hasMoved: twin.window.hands.moveOn

func currentPhoto(twin: Twin): string = string(twin.computer.memory.keepPhoto).toLowerAscii
  ## The file behind the original's pages, in small letters as ChampyToo writes it.

proc knowState*(twin: Twin) =
  ## Tell ChampyToo's display what the game would tell it.
  let memory = twin.computer.memory
  let counts = memory.readPageCounts
  twin.window.openPages = [clubPages: int(counts[3]), playerPages: int(counts[2]),
                           managerPages: int(counts[1])]
  twin.window.photos.areFixed = memory.read(photoStaysAt, uint8) != 0
  twin.window.photos.current = twin.currentPhoto
  twin.window.photos.chance = memory.readRandom

proc takePhoto*(twin: Twin) =
  ## The original begins a photo with the pixels that it had left of the last one, so that all of it
  ## is moved to the right. ChampyToo does not. So that the pages can be compared, it gets the photo
  ## of the original, if that is right but for this.
  let photos = twin.window.photos
  let chosen = photos.current
  photos.current = twin.currentPhoto
  photos.loaded = ""
  let clean = photos.load.picture.pixels
  photos.current = chosen
  let original = twin.computer.memory.view(photoAt, pictureSize, uint8)
  expect(findShift(original.toOpenArray(0, pictureSize - 1),
                   clean.toOpenArrayByte(0, pictureSize - 1)).isSome, "has another photo")
  copyMem(addr photos.shown.picture.pixels[0], original, pictureSize)

# --- Display twins ---
# Two displays for the same game: the host's, on which the original draws and finds what is
# clicked, and ChampyToo's own. Both get the same pages and the same input, and have to show the
# same picture and give the same answers.

const photoSeed = 5'u32

proc askAgain(twin: Twin): Option[int] =
  let question = twin.questions[^1]
  if question.patience.isSome: twin.window.askFor(question.patience)
  else: some(twin.window.ask(question.ignored))

proc lostEnter(twin: Twin; answer: Option[int]): bool =
  ## The original looks for the Enter key when it begins to ask, and throws all keys away when it
  ## ends: one that comes between is lost. ChampyToo hears of each.
  result = twin.enterCount > 0 and answer != some(doneTarget) and
    twin.questions[^1].answer == some(doneTarget)
  if result: dec twin.enterCount

proc askToo(twin: Twin) =
  ## Ask ChampyToo's display what the original's is being asked, if it was not yet.
  if twin.questions.len == 0 or twin.questions[^1].isAsked: return
  twin.questions[^1].isAsked = true
  twin.handOn
  let answer = twin.askAgain
  twin.questions[^1].answer = answer

template answerBoth(twin: Twin; question: Question; asking: untyped): untyped =
  ## Ask the original, and compare with what ChampyToo's display answers.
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

template showBoth(twin: Twin; hostShow, windowShow: untyped) =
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
  let photo = twin.currentPhoto
  expect(twin.window.photos.current == photo, "has the photo ", twin.window.photos.current,
         ", not ", photo)

proc askInVain(twin: Twin) =
  ## Let ChampyToo's display do what it can while a button is still held.
  twin.handOn
  try: expect(false, "answers ", twin.window.ask, " before the button is let go")
  except ScriptOver: discard

proc compareHeld*(twin: Twin) =
  ## Compare how a button looks that is held now. After this ChampyToo's display is of no more use.
  twin.askInVain
  twin.comparePage("a button that is held")

proc compareDragged*(twin: Twin) =
  ## Compare the outline of what is dragged now. Its dashes move by chance, but between the same
  ## corners. After this ChampyToo's display is of no more use.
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
  twin.showBoth(twin.host.show(page), twin.window.show(page.withPrintButton))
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
  ## The original only looks at this moment. ChampyToo also hears of a click that is over already.
  result = twin.host.isPressed
  twin.handOn
  if result: expect(twin.window.isPressed, "is not pressed")
  elif twin.script.isOver and twin.window.hands.held == {}:
    expect(not twin.window.isPressed, "is pressed")
  elif twin.computer.input.mouse.buttons == {}: twin.dropInput

method pressedKey(twin: Twin): Option[char] =
  ## A test can press a key when the original has just found none. ChampyToo hears of it next time.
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

proc newTwin(computer: Computer; host: Display): Twin =
  let (script, exchange, files) = (newScript(), newExchange(), computer.disk.game)
  let photos = newPhotos(files, Random(state: photoSeed))
  result = Twin(computer: computer, host: host, script: script, exchange: exchange,
                lettering: host.lettering, canvas: newPixelCanvas(files.readOriginalFonts),
                window: newWindowDisplay(exchange, script, photos, host.lettering,
                                         ShownOriginal(computer: computer)),
                lastMouse: restingMouse())
  result.window.settings = host.settings

proc watchWithTwin*(prepare: proc (twin: Twin) {.gcsafe.} = nil): Watch =
  ## For the options of a computer: a second display for all that ChampyToo shows on it.
  let twin = new Twin
  result = proc (computer: Computer; display: Display): Display =
    if twin.computer == nil:
      twin[] = computer.newTwin(display)[]
      if prepare != nil: prepare(twin)
    twin
