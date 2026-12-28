## The two displays of `display_twins.nim`: what is known of them, and how their pictures are
## compared.

import std/[deques, importutils, options, strutils, times]
import app/[clickables, exchange, hands, keyboard, photos, pixel_canvas, window_display]
import host/[computer, controls, graphics_card, input]
import host/photos as host_photos
import original_saves/[addresses, original_memory, random_reader]
import sim/games
import ui/[display, draw_commands]
import pixel_search, scripts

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
  pageAt = 0xA47702'u32.listed
  levelsAt = 0xA44C90'u32.listed
  photoStaysAt = 0xA44981'u32.listed
  photoAt = 0xA92702'u32.listed + 6 ## behind its size

privateAccess(Input) # for its keys
privateAccess(Photos) # for the picture that it has loaded
privateAccess(WindowDisplay) # for what it has not looked at yet

proc expect*(isRight: bool; words: varargs[string, `$`]) =
  if not isRight: raise newException(DifferentDisplay, "the port's display: " & words.join)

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
  ## Paint what the port's display has drawn.
  twin.window.finish
  for command in twin.exchange.takeDrawings:
    twin.canvas.carryOut(command)
    if twin.onCommand != nil: twin.onCommand(command)

proc hasSamePage*(twin: Twin): bool =
  ## Have both drawn the page that is there? Some the original draws by itself.
  twin.catchUp
  equalMem(twin.computer.memory.view(pageAt, pictureSize, uint8),
           addr twin.canvas.pictures[hiddenPage][], pictureSize)

proc comparePage*(twin: Twin; where: string; pressed = none(Control)) =
  ## The page that both have drawn has to be the same, with the same colors. When a button was
  ## `pressed`, the original has drawn its edges anew, over what else may be there.
  twin.catchUp
  let page = twin.computer.memory.view(pageAt, pictureSize, uint8)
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
  ## Let the port's display know of every step of the mouse and each key that the original gets.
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

proc knowState*(twin: Twin) =
  ## Tell the port's display what the game would tell it.
  let memory = twin.computer.memory
  let counts = memory.readPageCounts
  twin.window.openPages = [clubPages: int(counts[3]), playerPages: int(counts[2]),
                           managerPages: int(counts[1])]
  twin.window.photos.areFixed = memory.read(photoStaysAt, uint8) != 0
  twin.window.photos.current = string(memory.keepPhoto)
  twin.window.photos.chance = memory.readRandom

proc takePhoto*(twin: Twin) =
  ## The original begins a photo with the pixels that it had left of the last one, so that all of it
  ## is moved to the right. The port does not. So that the pages can be compared, it gets the photo
  ## of the original, if that is right but for this.
  let photos = twin.window.photos
  let chosen = photos.current
  photos.current = string(twin.computer.memory.keepPhoto)
  photos.loaded = ""
  let clean = photos.load.picture.pixels
  photos.current = chosen
  let original = twin.computer.memory.view(photoAt, pictureSize, uint8)
  expect(findShift(original.toOpenArray(0, pictureSize - 1),
                   clean.toOpenArrayByte(0, pictureSize - 1)).isSome, "has another photo")
  copyMem(addr photos.shown.picture.pixels[0], original, pictureSize)
