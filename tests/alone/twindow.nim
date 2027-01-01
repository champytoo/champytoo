## The window without a screen: where clicks land on the picture, what keys mean, what is drawn.

import std/[importutils, monotimes, options, os, sequtils, strutils, times, unicode]
import helpers/[suites, windows]
import app/[player_input, sdl, window]
import ui/[areas, controls, draw_commands, page, pictures, preferences]

const
  red = 7'u8 ## places in the palette
  blue = 8'u8
  green = 9'u8
  middle = MouseState(x: 320, y: 240)
  colors = block:
    var palette: Palette
    palette[red] = Color(red: 200, green: 30, blue: 30)
    palette[blue] = Color(red: 30, green: 30, blue: 200)
    palette[green] = Color(red: 30, green: 200, blue: 30)
    palette
let pointers = [arrow: repeat(char(blue), pointerSize * pointerSize),
                football: repeat(char(green), pointerSize * pointerSize)]

template seconds(body: untyped): float =
  ## How long something takes.
  let start = getMonoTime()
  body
  (getMonoTime() - start).inMilliseconds.float / 1000

func fill(color: uint8): seq[DrawCommand] =
  ## Show one color everywhere.
  @[DrawCommand(kind: fillCommand, color: color, box: wholePage),
    DrawCommand(kind: showCommand, canvas: shownScreen)]

proc colorAround(window: var GameWindow; place: (int, int)): Color =
  ## The color of a pixel of the window, also outside of the picture, which `colorAt` cannot see.
  privateAccess(GameWindow)
  window.hasNews = true
  window.refresh
  ensure setRenderLogicalPresentation(window.renderer, 0, 0, LOGICAL_PRESENTATION_DISABLED)
  let surface = renderReadPixels(window.renderer, nil)
  defer: destroySurface(surface)
  var alpha: uint8
  ensure readSurfacePixel(surface, cint(place[0]), cint(place[1]), result.red, result.green,
                          result.blue, alpha)

proc letPassAll(window: var GameWindow) =
  ## Go on until the window no longer draws itself again after a change, which it does for a second.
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
    check not window[].state.canShowCrt

  test "it keeps the shape of the picture when its size changes":
    let shown = getWindowFromID(onlyWindow())
    for (asked, given) in {(1200, 600): (800, 600), (600, 900): (600, 450), (960, 720): (960, 720)}:
      var width, height: cint
      ensure setWindowSize(shown, cint(asked[0]), cint(asked[1]))
      ensure getWindowSize(shown, width, height)
      check (width.int, height.int) == given
    discard window[].nextEvents

  test "it is drawn again while the player holds one of its edges":
    privateAccess(GameWindow)
    for (isHeld, isDrawn) in [(false, false), (true, true)]:
      window[].paint(fill(red))
      pushExposure(isHeld)
      check window.hasNews != isDrawn

  test "a screen without room for a large window is filled":
    check window[].isOnSmallScreen # 1024x768, without a real one

  test "the mouse is where it is on the picture":
    pushMotion(100, 100) # where it was when the window opened
    pushMotion(480, 360)
    pushButton(EVENT_MOUSE_BUTTON_DOWN, BUTTON_LEFT, 957, 717)
    pushButton(EVENT_MOUSE_BUTTON_UP, BUTTON_LEFT, 5000, -5)
    let states = window[].nextEvents.filterIt(it.kind == mouseEvent).mapIt(it.mouse)
    check states == [middle, MouseState(x: 638, y: 478, buttons: {leftButton}),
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

  test "a keyboard on the screen that was sent away comes back with a touch":
    window[].letType(true)
    var count: cint
    let windows = getWindows(count)
    defer: sdlFree(windows)
    discard stopTextInput(windows[0]) # as SDL does when the player sends it away
    for comesBack in [false, true]:
      if comesBack:
        for change in [EVENT_FINGER_DOWN, EVENT_FINGER_UP]: pushTouch(change, 5, 5)
      discard window[].nextEvents
      window[].letType(true)
      check textInputActive(windows[0]) == comesBack
    window[].letType(false)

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

  test "the wheel turns the later the further it is, and down is towards the player":
    for y in [-1.0, 0.5]: pushWheel(y)
    let rolls = window[].nextEvents.mapIt(it.roll)
    check rolls.mapIt(it.notches) == [1.0, -0.5]
    check rolls[0].at > 0 and rolls[1].at in rolls[0].at .. rolls[0].at + 1

  test "knows what the player has used last":
    window[].fulfill(WindowWishes(touch: alwaysTouch))
    for device in InputDevice:
      case device
      of mouseDevice:
        for change in [EVENT_MOUSE_BUTTON_DOWN, EVENT_MOUSE_BUTTON_UP]:
          pushButton(change, BUTTON_RIGHT, 5, 5)
      of keyboardDevice: pushKey(SDLK_UP)
      of controllerDevice: pushGamepadButton(GAMEPAD_BUTTON_DPAD_UP, isDown = true)
      of touchDevice:
        for change in [EVENT_FINGER_DOWN, EVENT_FINGER_UP]: pushTouch(change, 5, 5)
      discard window[].nextEvents
      check window[].state.device == device
    window[].fulfill(WindowWishes(touch: touchWithoutController))

  test "the keys that stand for a controller are known when they go down and come up":
    pushKey(SDLK_UP)
    pushKey(SDLK_UP, isRepeated = true)
    pushKey(SDLK_UP, isDown = false)
    pushKey(SDLK_LCTRL)
    pushKey(SDLK_DELETE)
    let events = window[].nextEvents
    check events.mapIt(it.kind) == [steeringPressed, steeringPressed, steeringReleased,
                                     steeringPressed, steeringPressed]
    check events.mapIt(it.key) == [upSteers, upSteers, upSteers, ctrlSteers, deleteSteers]
    check events.mapIt(it.isRepeated) == [false, true, false, false, false]

  test "the first finger on a touch screen is followed, with its place on the picture":
    pushTouch(EVENT_FINGER_DOWN, 480, 360)
    pushTouch(EVENT_FINGER_DOWN, 100, 100, finger = 2)
    pushTouch(EVENT_FINGER_MOTION, 960, 360)
    pushTouch(EVENT_FINGER_UP, 100, 100, finger = 2)
    pushTouch(EVENT_FINGER_CANCELED, 960, 360)
    pushTouch(EVENT_FINGER_DOWN, 9, 360)
    pushTouch(EVENT_FINGER_UP, 9, 360)
    let touches = window[].nextEvents.mapIt(it.touch)
    check touches.mapIt((it.x, it.y)) == [(320, 240), (639, 240), (639, 240), (6, 240), (6, 240)]
    check touches.mapIt(it.isDown) == [true, true, false, true, false]
    check touches.mapIt(it.isTaken) == [false, false, true, false, false]
    check touches.mapIt(it.isAtEdge) == [false, false, false, true, true]

  test "a finger means nothing while a controller is used, unless the player wants that":
    proc countTouches(): int =
      for change in [EVENT_FINGER_DOWN, EVENT_FINGER_UP]: pushTouch(change, 5, 5)
      window[].nextEvents.countIt(it.kind == touchEvent)
    for (touch, afterKey, afterButton) in [(touchWithoutController, 2, 0), (alwaysTouch, 2, 2),
                                           (neverTouch, 0, 0)]:
      window[].fulfill(WindowWishes(touch: touch))
      pushKey(SDLK_UP)
      discard window[].nextEvents
      check countTouches() == afterKey
      pushGamepadButton(GAMEPAD_BUTTON_DPAD_UP, isDown = true)
      discard window[].nextEvents
      check countTouches() == afterButton
      if afterButton == 0: # The screen stays off for as long as nothing else is used.
        check countTouches() == 0
        check (window[].state.device == controllerDevice)
    window[].fulfill(WindowWishes(touch: touchWithoutController))
    pushKey(SDLK_UP)
    discard window[].nextEvents

  test "the button of Android devices to go back does only that, whatever the player uses":
    for change in [EVENT_FINGER_DOWN, EVENT_FINGER_UP]: pushTouch(change, 5, 5)
    discard window[].nextEvents
    pushKey(SDLK_AC_BACK)
    pushKey(SDLK_AC_BACK, isRepeated = true)
    pushKey(SDLK_AC_BACK, isDown = false)
    let events = window[].nextEvents
    check events.len == 1 and events[0].kind == keyEvent and events[0].code == backKey.code
    check window[].state.device == touchDevice

  test "the button of a mouse to go back does that once, and clicks on nothing":
    for change in [EVENT_MOUSE_BUTTON_DOWN, EVENT_MOUSE_BUTTON_UP]:
      pushButton(change, BUTTON_X1, 300, 300)
    let events = window[].nextEvents
    check events.filterIt(it.kind == keyEvent).mapIt(it.code) == [backKey.code]
    check events.filterIt(it.kind == mouseEvent).allIt(it.mouse.buttons == {})
    check window[].state.device == mouseDevice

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

  test "a controller can have its buttons swapped, but what one has begun it also ends":
    const buttons = [GAMEPAD_BUTTON_SOUTH, GAMEPAD_BUTTON_EAST, GAMEPAD_BUTTON_WEST,
                     GAMEPAD_BUTTON_NORTH]
    const (usual, swapped) = ([actionCommand, backCommand, alternateCommand, doneCommand],
                              [backCommand, actionCommand, doneCommand, alternateCommand])
    for (areSwapped, commands) in [(true, swapped), (false, usual)]:
      window[].fulfill(WindowWishes(swapsButtons: areSwapped))
      for i, button in buttons:
        pushGamepadButton(button, isDown = true)
        check window[].nextEvents.mapIt((it.kind, it.command)) == [(commandBegun, commands[i])]
        window[].fulfill(WindowWishes(swapsButtons: not areSwapped))
        pushGamepadButton(button, isDown = false)
        check window[].nextEvents.mapIt((it.kind, it.command)) == [(commandEnded, commands[i])]
        window[].fulfill(WindowWishes(swapsButtons: areSwapped))

  test "a controller that is gone holds nothing any more":
    for axis in [GAMEPAD_AXIS_RIGHT_TRIGGER, GAMEPAD_AXIS_LEFTX]: pushStick(axis, int16.high)
    pushChange(EVENT_GAMEPAD_REMOVED)
    check window[].nextEvents.mapIt(it.kind) == [commandBegun, stickMoved, gamepadRemoved]
    for axis in [GAMEPAD_AXIS_RIGHT_TRIGGER, GAMEPAD_AXIS_LEFTY]: pushStick(axis, int16.high)
    let events = window[].nextEvents
    check events.mapIt(it.kind) == [commandBegun, stickMoved]
    check events[^1].stick == (0.0, 1.0)

  test "what is painted and the pointer are shown":
    const center = (480, 360) # of the window; a pixel of the original is one and a half of it
    window[].paint(@[colors.toCommand,
                     DrawCommand(kind: pointerShapeCommand, shapes: pointers)] & fill(red))
    window[].showPointer(some(middle), busy = false)
    check window[].colorAt(center) == colors[blue]
    check window[].colorAt((center[0] - 5, center[1])) == colors[red]
    window[].showPointer(some(middle), busy = true)
    check window[].colorAt(center) == colors[green]
    window[].showPointer(some(MouseState(x: 100, y: 240)), busy = true)
    check window[].colorAt(center) == colors[red]
    check window[].colorAt((150, center[1])) == colors[green]
    window[].showPointer(none(MouseState), busy = true) # nobody needs it
    check window[].colorAt((150, center[1])) == colors[red]
    check not cursorVisible()

  test "the colors of the page are around it where the screen is not 4:3, if the player wants that":
    let shown = getWindowFromID(onlyWindow())
    ensure setWindowAspectRatio(shown, 0, 0) # as if it filled such a screen
    window[].paint(fill(red) & @[
      DrawCommand(kind: fillCommand, color: green, box: area(320, 0, 320, 480)),
      DrawCommand(kind: showCommand, canvas: shownScreen)])
    for (size, places) in {(1200, 600): [(20, 300), (1180, 300)],
                           (600, 900): [(150, 20), (450, 880)]}:
      ensure setWindowSize(shown, cint(size[0]), cint(size[1]))
      discard window[].nextEvents
      for isAmbient in [true, false]:
        window[].fulfill(WindowWishes(isAmbient: isAmbient))
        for (place, color) in zip(places, [colors[red], colors[green]]):
          let around = window[].colorAround(place)
          for (part, full) in [(around.red, color.red), (around.green, color.green)]:
            check abs(part.float - (if isAmbient: 0.45 * full.float else: 0)) < 12
        check window[].colorAround((size[0] div 2 - 100, size[1] div 2)) == colors[red]
    ensure setWindowSize(shown, 960, 720)
    ensure setWindowAspectRatio(shown, 4 / 3, 4 / 3)
    discard window[].nextEvents

  test "what is selected glows, but stays as it is":
    window[].paint(fill(red))
    window[].showPointer(some(MouseState()), busy = true)
    window[].select(some(area(200, 100, 100, 20))) # 300 to 450 and 150 to 180 in the window
    let edge = window[].colorAt((298, 165))
    check edge.green > 150 and edge.blue > 60
    check window[].colorAt((288, 165)).red < colors[red].red # its shadow
    for place in [(303, 165), (375, 150), (375, 177), (447, 165), (270, 165), (375, 120)]:
      check window[].colorAt(place) == colors[red]
    window[].select(none(Area))
    check window[].colorAt((298, 165)) == colors[red]

  test "a note lies on the picture for five seconds, also when the game shows something else":
    const (onNote, beside) = ((900, 5), (600, 5))
    var gray: Palette
    for i in gray.low .. gray.high: gray[i] = Color(red: 90, green: 90, blue: 90)
    window[].paint(@[gray.toCommand] & fill(red))
    window[].showNote("screenshot.png")
    window[].paint(@[colors.toCommand] & fill(green))
    check window[].colorAt(beside) == colors[green]
    check window[].colorAt(onNote) != colors[green]
    window[].letPass(4.9)
    check window[].colorAt(onNote) != colors[green]
    window[].letPass(0.2)
    check window[].colorAt(onNote) == colors[green]

  test "a note is a short one if the other is wider than the picture":
    window[].paint(@[colors.toCommand] & fill(green))
    for (text, isShort) in {"screenshot.png": false, "folder/".repeat(20): true}:
      window[].showNote(text, short = "png")
      check (window[].colorAt((870, 5)) == colors[green]) == isShort
      check window[].colorAt((945, 5)) != colors[green]
    window[].hideNote

  test "the screen goes dark before what fades in is painted, and comes back":
    const place = (300, 300)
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
