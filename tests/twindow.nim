## The window without a screen: where clicks land on the picture, what keys mean, what is drawn.
##
## Needs nothing of the original.

import std/[options, os, sequtils, strutils]
import app/[fading, folder_dialog, player_action, sdl, window]
import io/[fonts, game_files]
import ui/[areas, draw_commands, folder_answer, game_fonts, lettering, mouse, pictures]
import invented_files, suites
from folders import newFolder

putEnv("SDL_VIDEO_DRIVER", "dummy")
putEnv("SDL_RENDER_DRIVER", "software")
# The stick of a real controller trembles, and what it says would mix with what the tests say.
putEnv("SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT", "0x0000/0x0000")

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

proc pushButton(kind: EventType; button: uint8; x, y: float) =
  var event: Event
  event.`type` = kind
  event.button.button = button
  event.button.windowID = onlyWindow()
  event.button.x = x
  event.button.y = y
  discard pushEvent(event)

proc pushKey(key: uint32) =
  var event: Event
  event.`type` = EVENT_KEY_DOWN
  event.key.key = key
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
  colors = block:
    var palette: Palette
    palette[red] = Color(red: 200, green: 30, blue: 30)
    palette[blue] = Color(red: 30, green: 30, blue: 200)
    palette
let pointer = repeat(char(blue), pointerSize * pointerSize)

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

suite "the window":
  let window = new GameWindow
  window[].open("test", openGameFiles(inventedFolder).readGameFonts)
  discard window[].nextActions

  test "the mouse is where it is on the picture":
    pushMotion(480, 360)
    pushButton(EVENT_MOUSE_BUTTON_DOWN, BUTTON_LEFT, 957, 717)
    pushButton(EVENT_MOUSE_BUTTON_UP, BUTTON_LEFT, 5000, -5)
    let states = window[].nextActions.filterIt(it.kind == mouseAction).mapIt(it.mouse)
    check states == [MouseState(x: 320, y: 240), MouseState(x: 638, y: 478, buttons: {leftButton}),
                     MouseState(x: 639, y: 0)]

  test "keys reach the game by the codes that the original knows":
    pushKey(SDLK_RETURN)
    pushText("a*Z")
    pushKey(SDLK_F11)
    let actions = window[].nextActions
    check actions.filterIt(it.kind == keyAction).mapIt(it.code) == [0x1C0D'u16, 0x61, 0x2A, 0x5A]
    check actions.countIt(it.kind == fullscreenAction) == 1

  test "a game controller is understood":
    pushGamepadButton(GAMEPAD_BUTTON_SOUTH, isDown = true)
    pushGamepadButton(GAMEPAD_BUTTON_SOUTH, isDown = false)
    pushStick(GAMEPAD_AXIS_LEFTX, int16.high)
    pushStick(GAMEPAD_AXIS_LEFTY, -int16.high)
    let actions = window[].nextActions
    check actions.mapIt(it.kind) == [gamepadPressed, gamepadReleased, stickMoved, stickMoved]
    check actions[0].button == padA
    check actions[3].stick == (1.0, -1.0)

  test "what the player answers in the dialog for a folder arrives":
    prepare()
    proc answer(folders: openArray[string]): FolderAnswer =
      ## As the library tells it.
      let list = allocCStringArray(folders)
      defer: deallocCStringArray(list)
      tellAnswer(nil, list, -1)
      window[].nextActions.filterIt(it.kind == folderAction)[0].answer
    check answer(["/games/für mich"]).folder == "/games/für mich"
    check answer([]).kind == noFolder
    tellAnswer(nil, nil, -1)
    check window[].nextActions[0].answer.kind == noDialog

  test "what is painted, the pointer and each single pixel are shown":
    const middle = (480, 360) # of the window; a pixel of the original is one and a half of it
    window[].paint(@[DrawCommand(kind: paletteCommand, palette: colors),
                     DrawCommand(kind: pointerShapeCommand, shape: pointer),
                     DrawCommand(kind: fillCommand, color: red, box: area(0, 0, 640, 480)),
                     DrawCommand(kind: showCommand, canvas: shownScreen)])
    window[].showPointer(MouseState(x: 320, y: 240), busy = false)
    check window[].colorAt(middle) == colors[blue]
    check window[].colorAt((middle[0] - 5, middle[1])) == colors[red]
    window[].showPointer(MouseState(x: 320, y: 240), busy = true)
    check window[].colorAt(middle) == colors[red]

    pushKey(SDLK_F9)
    check window[].nextActions.anyIt(it.kind == switchPictureAction)
    let stripes = repeat(char(red) & char(blue), pictureWidth * pictureHeight div 2)
    window[].paint(@[DrawCommand(kind: pictureCommand, isPhoto: true,
                                 picture: PixelPicture(area: wholePage, pixels: stripes)),
                     DrawCommand(kind: showCommand, canvas: shownScreen)])
    let places = (0 .. 5).toSeq.mapIt((middle[0] + it, middle[1])) # on both, and on two edges
    check places.anyIt(window[].colorAt(it) notin [colors[red], colors[blue]])
    window[].switchPicture
    check places.allIt(window[].colorAt(it) in [colors[red], colors[blue]])
    window[].showPointer(MouseState(x: 320, y: 240), busy = false)
    check places.allIt(window[].colorAt(it) == colors[blue])

  test "texts are written in the fonts that came last":
    func paintLetter(fonts: seq[DrawCommand]): seq[DrawCommand] =
      fonts & @[DrawCommand(kind: fillCommand, color: red, box: area(0, 0, 640, 480)),
                DrawCommand(kind: textCommand, text: "H", size: title, color: blue),
                DrawCommand(kind: showCommand, canvas: shownScreen)]
    var square = Font(height: 32)
    square.characters['H'] = Character(width: 32)
    for y in 0 ..< 32:
      for x in 0 ..< 32: square.characters['H'].pixels.add (x, y)
    let place = (39, 45) # near the lower right corner of such a letter
    window[].showPointer(MouseState(), busy = true)
    window[].paint(paintLetter(@[]))
    check window[].colorAt(place) == colors[red]
    window[].paint(paintLetter(@[DrawCommand(kind: fontsCommand, fonts: repeat(square, 7))]))
    check window[].colorAt(place) == colors[blue]
    window[].switchPicture
    check window[].colorAt(place) == colors[blue]
    window[].switchPicture

  test "what is selected glows, but stays as it is":
    window[].switchPicture
    window[].paint(@[DrawCommand(kind: fillCommand, color: red, box: area(0, 0, 640, 480)),
                     DrawCommand(kind: showCommand, canvas: shownScreen)])
    window[].showPointer(MouseState(), busy = true)
    window[].select(some(area(200, 100, 100, 20))) # 300 to 450 and 150 to 180 in the window
    let edge = window[].colorAt((298, 165))
    check edge.green > 150 and edge.blue > 60
    check window[].colorAt((288, 165)).red < colors[red].red # its shadow
    for place in [(303, 165), (375, 153), (375, 177), (447, 165), (270, 165), (375, 120)]:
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
