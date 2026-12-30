## The window without a screen: where clicks land on the picture, what keys mean, what is drawn.
##
## Needs nothing of the original.

import std/[atomics, monotimes, options, os, sequtils, strutils, times, unicode]
import helpers/suites
import app/[game_session, player_input, playing, sdl, window, window_display]
import io/game_files
import sim/random
import ui/[areas, controls, display, draw_commands, lettering, page, pictures]
from helpers/folders import newFolder

putEnv("SDL_VIDEO_DRIVER", "dummy")
putEnv("SDL_RENDER_DRIVER", "software")
# The stick of a real controller trembles, and what it says would mix with what the tests say.
putEnv("SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT", "0x0000/0x0000")

const usualPlace = area(32, 24, 960, 720) ## on a screen of 1024x768, which is no real one

proc openUsual(window: ref GameWindow) =
  window[].open("test", readGameFonts(), kept = some(usualPlace))

proc onlyWindow(): uint32 =
  ## The number of the window that these events belong to.
  var count: cint
  let windows = getWindows(count)
  defer: sdlFree(windows)
  getWindowID(windows[0])

proc pushMotion(x, y: float) =
  var event: Event
  event.`type` = EVENT_MOUSE_MOTION
  event.motion.windowID = onlyWindow()
  event.motion.x = x
  event.motion.y = y
  discard pushEvent(event)

proc pushChange(kind: EventType) =
  ## Something about the window itself.
  var event: Event
  event.`type` = kind
  event.window.windowID = onlyWindow()
  discard pushEvent(event)

proc pushButton(kind: EventType; button: uint8; x, y: float) =
  var event: Event
  event.`type` = kind
  event.button.button = button
  event.button.windowID = onlyWindow()
  event.button.x = x
  event.button.y = y
  discard pushEvent(event)

proc pushKey(key: uint32; isDown = true; isRepeated = false) =
  var event: Event
  event.`type` = if isDown: EVENT_KEY_DOWN else: EVENT_KEY_UP
  event.key.key = key
  (event.key.down, event.key.repeat) = (isDown, isRepeated)
  discard pushEvent(event)

proc pushLetter(key: Scancode; modifiers = 0'u32) =
  ## A key as the system sends it when nobody types a text.
  var event: Event
  event.`type` = EVENT_KEY_DOWN
  (event.key.scancode, event.key.`mod`, event.key.down) = (key, Keymod(modifiers), true)
  event.key.key = getKeyFromScancode(key, Keymod(modifiers), true)
  discard pushEvent(event)

proc pushText(text: cstring) =
  var event: Event
  event.`type` = EVENT_TEXT_INPUT
  event.text.text = text
  discard pushEvent(event)

proc pushGamepadButton(button: sdl3.GamepadButton; isDown: bool) =
  var event: Event
  event.`type` = if isDown: EVENT_GAMEPAD_BUTTON_DOWN else: EVENT_GAMEPAD_BUTTON_UP
  event.gbutton.button = uint8(button)
  event.gbutton.down = isDown
  discard pushEvent(event)

proc pushStick(axis: GamepadAxis; value: int16) =
  var event: Event
  event.`type` = EVENT_GAMEPAD_AXIS_MOTION
  event.gaxis.axis = uint8(axis)
  event.gaxis.value = value
  discard pushEvent(event)

const
  red = 7'u8 ## places in the palette
  blue = 8'u8
  green = 9'u8
  colors = block:
    var palette: Palette
    palette[red] = Color(red: 200, green: 30, blue: 30)
    palette[blue] = Color(red: 30, green: 30, blue: 200)
    palette[green] = Color(red: 30, green: 200, blue: 30)
    palette
let pointers = [arrow: repeat(char(blue), pointerSize * pointerSize),
                football: repeat(char(green), pointerSize * pointerSize)]

proc colorAt(window: var GameWindow; place: (int, int)): Color =
  ## The color of a pixel of the window, in a picture that it saves.
  window.refresh
  let path = newFolder() / "picture.png"
  window.savePicture(path)
  let surface = loadPNG(cstring(path))
  defer: destroySurface(surface)
  var alpha: uint8
  doAssert readSurfacePixel(surface, cint(place[0]), cint(place[1]), result.red,
                            result.green, result.blue, alpha)

template seconds(body: untyped): float =
  ## How long something takes.
  let start = getMonoTime()
  body
  (getMonoTime() - start).inMilliseconds.float / 1000

proc letPassAll(window: var GameWindow) =
  ## Go on until the window no longer draws itself again after a change.
  discard window.nextEvents
  sleep(1050)
  window.refresh

suite "the place of the window":
  const
    laptop = area(0, 30, 1512, 850) ## below the bar at the top of the desktop
    beside = area(1512, 0, 2560, 1440)

  test "is the middle of the main screen at first, and it is as large as everything else":
    check placeWindow(none(Area), @[laptop, beside], scale = 1) == area(276, 95, 960, 720)
    let large = area(0, 0, 3840, 2100) # with a system that shows all twice as large
    check placeWindow(none(Area), @[large], scale = 2) == area(960, 330, 1920, 1440)

  test "has room on a small screen":
    check placeWindow(none(Area), @[area(0, 0, 1366, 728)], scale = 1) == area(246, 36, 873, 655)

  test "is where it was, but only if that is still on a screen":
    for kept in [area(10, 60, 800, 600), area(1600, 100, 1280, 960)]:
      check placeWindow(some(kept), @[laptop, beside], scale = 1) == kept
    let place = placeWindow(some(area(1600, 100, 1280, 960)), @[laptop], scale = 1)
    check place.x > 0 and place.y > laptop.y and place.y + place.height < 880
    check abs(place.width * 3 - place.height * 4) < 4

suite "the window":
  let window = new GameWindow
  window.openUsual
  doAssert $getCurrentVideoDriver() == "dummy", "an earlier suite has not closed the library"
  discard window[].nextEvents

  test "says that no effects of a CRT can be drawn without a graphics card":
    check not window[].canShowCrt

  test "a screen without room for a large window is filled":
    check window[].isOnSmallScreen # 1024x768, without a real one

  test "the mouse is where it is on the picture":
    pushMotion(100, 100) # where it was when the window opened
    pushMotion(480, 360)
    pushButton(EVENT_MOUSE_BUTTON_DOWN, BUTTON_LEFT, 957, 717)
    pushButton(EVENT_MOUSE_BUTTON_UP, BUTTON_LEFT, 5000, -5)
    let states = window[].nextEvents.filterIt(it.kind == mouseEvent).mapIt(it.mouse)
    check states == [MouseState(x: 320, y: 240), MouseState(x: 638, y: 478, buttons: {leftButton}),
                     MouseState(x: 639, y: 0)]

  test "the mouse is not moved by a window that comes and goes, but by the player after that":
    pushMotion(200, 200)
    for change in [EVENT_WINDOW_FOCUS_LOST, EVENT_WINDOW_FOCUS_GAINED,
                   EVENT_WINDOW_ENTER_FULLSCREEN]:
      pushChange(change)
      pushMotion(-5, -5)
      pushMotion(3, 0)
    check window[].nextEvents.mapIt(it.kind) == [mouseEvent, windowLeft]
    pushMotion(60, 0)
    pushMotion(61, 3)
    check window[].nextEvents.mapIt((it.mouse.x, it.mouse.y)) == [(40, 0), (40, 2)]
    pushChange(EVENT_WINDOW_FOCUS_GAINED)
    pushButton(EVENT_MOUSE_BUTTON_DOWN, BUTTON_LEFT, 63, 3)
    pushButton(EVENT_MOUSE_BUTTON_UP, BUTTON_LEFT, 63, 3)
    check window[].nextEvents.mapIt(it.mouse.buttons) == [{leftButton}, {}]

  test "sleeps while nothing happens, until something wakes it":
    discard window[].nextEvents # and nothing else is left
    window[].letPassAll
    let slept = seconds: discard window[].nextEvents(asleep)
    check slept > 0.1
    wakeWindow()
    let woken = seconds: discard window[].nextEvents(asleep)
    check woken < 0.1

  test "looks at a controller many times a second, but not while another window is used":
    var waited: seq[float]
    pushChange(EVENT_GAMEPAD_ADDED)
    for change in [EVENT_WINDOW_FOCUS_GAINED, EVENT_WINDOW_FOCUS_LOST]:
      pushChange(change)
      window[].letPassAll
      waited.add(seconds do: discard window[].nextEvents(asleep))
    check waited[0] < 0.1 and waited[1] > 0.1
    for change in [EVENT_GAMEPAD_REMOVED, EVENT_WINDOW_FOCUS_GAINED]: pushChange(change)
    discard window[].nextEvents

  test "keys and letters reach the game":
    for key in [SDLK_ESCAPE, SDLK_RETURN, SDLK_KP_ENTER]: pushKey(key)
    pushText("a*Zð")
    pushKey(SDLK_F11)
    let events = window[].nextEvents
    check events.filterIt(it.kind == keyEvent).mapIt(it.code) ==
      [escapeKey.code, enterKey.code, enterKey.code, 'a'.code, '*'.code, 'Z'.code,
       "ð".runeAt(0).code]
    check events.countIt(it.kind == commandBegun and it.command == fullScreenCommand) == 1

  test "letters count without a text from the system, but not with one or with Ctrl":
    proc pushLetters() =
      pushLetter(SCANCODE_SPACE)
      pushLetter(SCANCODE_8, KMOD_LSHIFT)
      pushLetter(SCANCODE_KP_MULTIPLY)
      pushLetter(SCANCODE_A, KMOD_LCTRL)
      pushLetter(SCANCODE_F5)
    window[].letType(false)
    pushLetters()
    check window[].nextEvents.mapIt(it.code) == [' '.code, '*'.code, '*'.code]
    window[].letType(true)
    pushLetters()
    check window[].nextEvents.len == 0

  test "the system is asked for texts while one is typed, but not with a controller":
    proc takesTexts(): bool =
      var count: cint
      let windows = getWindows(count)
      defer: sdlFree(windows)
      textInputActive(windows[0])
    for (isTyping, usesGamepad) in [(false, false), (true, false), (true, true), (true, false),
                                    (false, false)]:
      if usesGamepad: pushGamepadButton(GAMEPAD_BUTTON_DPAD_UP, isDown = true)
      else: pushKey(SDLK_UP)
      discard window[].nextEvents
      window[].letType(isTyping)
      check takesTexts() == (isTyping and not usesGamepad)

  test "remembers its place, but not the one that it has while it fills the screen":
    window[].fillScreen(false)
    check window[].settings == WindowSettings(place: usualPlace)
    window[].fillScreen(true)
    pushChange(EVENT_WINDOW_RESIZED)
    discard window[].nextEvents
    check window[].settings == WindowSettings(place: usualPlace, fillsScreen: true)
    window[].fillScreen(false)
    discard window[].nextEvents
    check window[].settings == WindowSettings(place: usualPlace)

  test "notices when the player fills the screen by the means of the system":
    for (change, fills) in {EVENT_WINDOW_ENTER_FULLSCREEN: true,
                            EVENT_WINDOW_LEAVE_FULLSCREEN: false}:
      pushChange(change)
      discard window[].nextEvents
      check window[].state.fillsScreen == fills

  test "always fills the screen where there is no desktop":
    putEnv("XDG_CURRENT_DESKTOP", "gamescope")
    window[].fillScreen(true)
    window[].fillScreen(false)
    check window[].state.fillsScreen
    delEnv("XDG_CURRENT_DESKTOP")
    window[].fillScreen(false)
    check not window[].state.fillsScreen

  test "knows what the player has used last":
    for device in InputDevice:
      case device
      of mouseDevice:
        for change in [EVENT_MOUSE_BUTTON_DOWN, EVENT_MOUSE_BUTTON_UP]:
          pushButton(change, BUTTON_RIGHT, 5, 5)
      of keyboardDevice: pushKey(SDLK_UP)
      of controllerDevice: pushGamepadButton(GAMEPAD_BUTTON_DPAD_UP, isDown = true)
      discard window[].nextEvents
      check window[].state.device == device

  test "the keys that stand for a controller are known when they go down and come up":
    pushKey(SDLK_UP)
    pushKey(SDLK_UP, isRepeated = true)
    pushKey(SDLK_UP, isDown = false)
    pushKey(SDLK_LCTRL)
    pushKey(SDLK_DELETE)
    pushKey(SDLK_AC_BACK) # a button of Android devices
    let events = window[].nextEvents
    check events.mapIt(it.kind) == [steeringPressed, steeringPressed, steeringReleased,
                                     steeringPressed, steeringPressed, steeringPressed]
    check events.mapIt(it.key) == [upSteers, upSteers, upSteers, ctrlSteers, deleteSteers,
                                   deleteSteers]
    check events.mapIt(it.isRepeated) == [false, true, false, false, false, false]

  test "Select changes the speed when it comes up, unless it was held with Start to quit":
    pushGamepadButton(GAMEPAD_BUTTON_BACK, isDown = true)
    check window[].nextEvents.len == 0
    pushGamepadButton(GAMEPAD_BUTTON_BACK, isDown = false)
    check window[].nextEvents.mapIt((it.kind, it.command)) == [(commandBegun, speedCommand)]
    for (first, second) in [(GAMEPAD_BUTTON_BACK, GAMEPAD_BUTTON_START),
                            (GAMEPAD_BUTTON_START, GAMEPAD_BUTTON_BACK)]:
      for isDown in [true, false]:
        for button in [first, second]: pushGamepadButton(button, isDown)
      let commands = window[].nextEvents.mapIt(it.command)
      check commands.count(quitCommand) == 1 and speedCommand notin commands

  test "a game controller is understood":
    pushGamepadButton(GAMEPAD_BUTTON_SOUTH, isDown = true)
    pushGamepadButton(GAMEPAD_BUTTON_SOUTH, isDown = false)
    pushStick(GAMEPAD_AXIS_LEFTX, int16.high)
    pushStick(GAMEPAD_AXIS_LEFTY, -int16.high)
    let events = window[].nextEvents
    check events.mapIt(it.kind) == [commandBegun, commandEnded, stickMoved, stickMoved]
    check events[0].command == actionCommand
    pushGamepadButton(GAMEPAD_BUTTON_NORTH, isDown = true)
    check window[].nextEvents.mapIt(it.command) == [doneCommand]
    check events[3].stick == (1.0, -1.0)
    for (button, isDown) in [(GAMEPAD_BUTTON_BACK, true), (GAMEPAD_BUTTON_START, true),
                             (GAMEPAD_BUTTON_SOUTH, true), (GAMEPAD_BUTTON_START, false),
                             (GAMEPAD_BUTTON_BACK, false), (GAMEPAD_BUTTON_START, true)]:
      pushGamepadButton(button, isDown)
    let chord = window[].nextEvents
    check chord.mapIt(it.kind) == [commandBegun, commandBegun, commandEnded, commandBegun]
    check chord.mapIt(it.command) == [quitCommand, actionCommand, mainMenuCommand, mainMenuCommand]
    for far in [0.4, 0.6, 0.4, 0.6, 0.1]:
      pushStick(GAMEPAD_AXIS_RIGHT_TRIGGER, int16(far * int16.high.float))
    let pulls = window[].nextEvents
    check pulls.mapIt(it.kind) == [commandBegun, commandEnded]
    check pulls.allIt(it.command == bottomCommand)

  test "a controller that is gone holds nothing any more":
    for axis in [GAMEPAD_AXIS_RIGHT_TRIGGER, GAMEPAD_AXIS_LEFTX]: pushStick(axis, int16.high)
    pushChange(EVENT_GAMEPAD_REMOVED)
    check window[].nextEvents.mapIt(it.kind) == [commandBegun, stickMoved, gamepadRemoved]
    for axis in [GAMEPAD_AXIS_RIGHT_TRIGGER, GAMEPAD_AXIS_LEFTY]: pushStick(axis, int16.high)
    let events = window[].nextEvents
    check events.mapIt(it.kind) == [commandBegun, stickMoved]
    check events[^1].stick == (0.0, 1.0)

  test "what is painted, the pointer and each single pixel are shown":
    const middle = (480, 360) # of the window; a pixel of the original is one and a half of it
    window[].paint(@[DrawCommand(kind: paletteCommand, palette: colors),
                     DrawCommand(kind: pointerShapeCommand, shapes: pointers),
                     DrawCommand(kind: fillCommand, color: red, box: area(0, 0, 640, 480)),
                     DrawCommand(kind: showCommand, canvas: shownScreen)])
    window[].showPointer(some(MouseState(x: 320, y: 240)), busy = false)
    check window[].colorAt(middle) == colors[blue]
    check window[].colorAt((middle[0] - 5, middle[1])) == colors[red]
    window[].showPointer(some(MouseState(x: 320, y: 240)), busy = true)
    check window[].colorAt(middle) == colors[green]
    window[].showPointer(some(MouseState(x: 100, y: 240)), busy = true)
    check window[].colorAt(middle) == colors[red]
    check window[].colorAt((150, middle[1])) == colors[green]
    window[].showPointer(none(MouseState), busy = true) # nobody needs it
    check window[].colorAt((150, middle[1])) == colors[red]
    check not cursorVisible()

    pushKey(SDLK_F9)
    check window[].nextEvents.mapIt(it.command) == [Command.pictureCommand]
    let stripes = repeat(char(red) & char(blue), pictureWidth * pictureHeight div 2)
    window[].paint(@[DrawCommand(kind: pictureCommand, isPhoto: true,
                                 picture: PixelPicture(area: wholePage, pixels: stripes)),
                     DrawCommand(kind: showCommand, canvas: shownScreen)])
    let places = (0 .. 5).toSeq.mapIt((middle[0] + it, middle[1])) # on both, and on two edges
    check places.anyIt(window[].colorAt(it) notin [colors[red], colors[blue]])
    window[].switchPicture
    check places.allIt(window[].colorAt(it) in [colors[red], colors[blue]])
    window[].showPointer(some(MouseState(x: 320, y: 240)), busy = false)
    check places.allIt(window[].colorAt(it) == colors[blue])

  test "what is selected glows, but stays as it is":
    window[].switchPicture
    window[].paint(@[DrawCommand(kind: fillCommand, color: red, box: area(0, 0, 640, 480)),
                     DrawCommand(kind: showCommand, canvas: shownScreen)])
    window[].showPointer(some(MouseState()), busy = true)
    window[].select(some(area(200, 100, 100, 20))) # 300 to 450 and 150 to 180 in the window
    let edge = window[].colorAt((298, 165))
    check edge.green > 150 and edge.blue > 60
    check window[].colorAt((288, 165)).red < colors[red].red # its shadow
    for place in [(303, 165), (375, 150), (375, 177), (447, 165), (270, 165), (375, 120)]:
      check window[].colorAt(place) == colors[red]
    window[].select(none(Area))
    check window[].colorAt((298, 165)) == colors[red]

  test "the screen goes dark before what fades in is painted, and comes back":
    const place = (300, 300)
    func fill(color: uint8): seq[DrawCommand] =
      @[DrawCommand(kind: fillCommand, color: color, box: area(0, 0, 640, 480)),
        DrawCommand(kind: showCommand, canvas: shownScreen)]
    window[].paint(fill(red))
    window[].paint(DrawCommand(kind: fadeCommand) & fill(blue))
    check window[].colorAt(place) == colors[red]
    window[].letPass(fadeTime / 2)
    check window[].colorAt(place).red in colors[red].red div 3 .. colors[red].red div 3 * 2
    window[].letPass(fadeTime)
    check window[].colorAt(place) == Color()
    window[].paint(@[])
    window[].letPass(fadeTime)
    check window[].colorAt(place) == colors[blue]

  window[].close

var wasKept: Atomic[bool]

proc playOnePage(display: WindowDisplay) {.gcsafe.} =
  ## A game that is kept when the player leaves.
  display.show(newPage(display.lettering))
  try: discard display.ask
  except PlayerLeft:
    wasKept.store(true)
    raise

proc playUntilQuit(display: WindowDisplay) {.gcsafe.} =
  display.show(newPage(display.lettering))
  try: discard display.ask
  except PlayerQuit: discard

proc rest(display: WindowDisplay) {.gcsafe.} =
  ## A game that shows a page, and then waits longer than the screen stays on.
  display.show(newPage(display.lettering))
  discard display.askFor(some(initDuration(milliseconds = 600)))

proc keepMoving(display: WindowDisplay) {.gcsafe.} =
  ## A game that takes as long, but always shows something else.
  for number in 1 .. 12:
    var page = newPage(display.lettering)
    page.addTextBox(area(0, 0, 100, 20), $number, style(small, silver), box(darkBlue))
    display.show(page)
    discard display.askFor(some(initDuration(milliseconds = 50)))

var hasSeenWindow: Atomic[bool]

proc fillTheScreen(display: WindowDisplay) {.gcsafe.} =
  ## A game with a switch for that.
  display.show(newPage(display.lettering))
  let before = display.window.fillsScreen
  display.fillScreen(true)
  let after = display.window.fillsScreen # at once, for the next page
  discard display.askFor(some(initDuration(milliseconds = 200)))
  hasSeenWindow.store(not before and after and display.window.fillsScreen)

const someButton = area(100, 200, 200, 40)

proc computeAfterClick(display: WindowDisplay) {.gcsafe.} =
  ## A game that is busy after a click, and ends without another page.
  var page = newPage(display.lettering)
  page.addTextBox(someButton, "", style(small, silver), box(darkBlue))
  page.targets.add Target(number: 1, area: someButton, box: some(box(darkBlue)))
  display.show(page)
  discard display.ask
  sleep(600)

suite "a window with a game":
  test "fills the screen when the game asks for it":
    let window = new GameWindow
    window.openUsual
    let session = startSession(openGameFiles(newFolder()), Random(state: 1), fillTheScreen)
    check window.play(session).reason == exited
    check window[].state.fillsScreen and hasSeenWindow.load
    window[].close

  test "shows a football at the end of what was selected with the keyboard, while it computes":
    let window = new GameWindow
    window.openUsual
    for key in [SCANCODE_DOWN, SCANCODE_RETURN]: pushLetter(key)
    let session = startSession(openGameFiles(newFolder()), Random(state: 1), computeAfterClick)
    check window.play(session).reason == exited
    window[].select(none(Area)) # nothing glows any more
    check window[].colorAt((435, 323)).red > 200 # its upper edge, which is white
    check window[].colorAt((300, 323)).red < 50
    window[].close

  test "lets the screen go dark while nothing happens, but not while the game goes on":
    let window = new GameWindow
    window.openUsual
    for (game, mayDim) in [(Game(rest), true), (Game(keepMoving), false)]:
      let session = startSession(openGameFiles(newFolder()), Random(state: 1), game)
      check window.play(session, dimsAfter = initDuration(milliseconds = 200)).reason == exited
      check screenSaverEnabled() == mayDim
    window[].close

  test "lets the game go on after somebody quits, but not after they close the window":
    let window = new GameWindow
    window.openUsual
    for reason in [exited, left]:
      if reason == exited: pushText("*") else: pushChange(EVENT_QUIT)
      let session = startSession(openGameFiles(newFolder()), Random(state: 1), playUntilQuit)
      check window.play(session).reason == reason
    window[].close

suite "a window that fails":
  test "ends the program only after the game is kept":
    let window = new GameWindow
    window.openUsual
    let session = startSession(openGameFiles(newFolder()), Random(state: 1), playOnePage)
    var count: cint
    let windows = getWindows(count)
    destroyRenderer(getRenderer(windows[0])) # as if the graphics card was gone
    sdlFree(windows)
    expect SdlError: discard window.play(session)
    check wasKept.load
    check session.ending.isSome and session.ending.get.reason == left
    window[].close
