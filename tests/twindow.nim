## The window without a screen: where clicks land on the picture, what keys mean, what is drawn.

import std/[options, os, sequtils, strutils]
import app/[player_action, sdl, window]
import host/[drawing, graphics_card, input]
import io/game_files
import ui/[areas, game_fonts, pictures]
import player, suites

putEnv("SDL_VIDEO_DRIVER", "dummy")
putEnv("SDL_RENDER_DRIVER", "software")
# The stick of a real controller trembles, and what it says would mix with what the tests say.
putEnv("SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT", "0x0000/0x0000")

{.push header: "<SDL3/SDL.h>".}
proc pushEvent(event: ptr Event): bool {.importc: "SDL_PushEvent".}
proc getWindows(count: ptr cint): ptr ptr Window {.importc: "SDL_GetWindows".}
proc getWindowId(window: ptr Window): uint32 {.importc: "SDL_GetWindowID".}
proc loadPng(path: cstring): ptr Surface {.importc: "SDL_LoadPNG".}
proc readSurfacePixel(surface: ptr Surface; x, y: cint; red, green, blue, alpha: ptr uint8): bool
  {.importc: "SDL_ReadSurfacePixel".}
{.pop.}

proc onlyWindow(): uint32 =
  ## The number of the window that these events belong to.
  let windows = getWindows(nil)
  defer: free(windows)
  getWindowId(windows[])

proc pushMotion(x, y: float) =
  var event: Event
  event.`type` = eventMouseMotion
  event.motion.windowID = onlyWindow()
  event.motion.x = x
  event.motion.y = y
  discard pushEvent(addr event)

proc pushButton(kind: EventType; button: uint8; x, y: float) =
  var event: Event
  event.`type` = kind
  event.button.button = button
  event.button.windowID = onlyWindow()
  event.button.x = x
  event.button.y = y
  discard pushEvent(addr event)

proc pushKey(key: uint32) =
  var event: Event
  event.`type` = eventKeyDown
  event.key.key = key
  discard pushEvent(addr event)

proc pushText(text: cstring) =
  var event: Event
  event.`type` = eventTextInput
  event.text.text = text
  discard pushEvent(addr event)

proc pushGamepadButton(number: uint8; isDown: bool) =
  var event: Event
  event.`type` = if isDown: eventGamepadButtonDown else: eventGamepadButtonUp
  event.gbutton.button = number
  event.gbutton.down = isDown
  discard pushEvent(addr event)

proc pushStick(axis: uint8; value: int16) =
  var event: Event
  event.`type` = eventGamepadAxisMotion
  event.gaxis.axis = axis
  event.gaxis.value = value
  discard pushEvent(addr event)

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
  let surface = loadPng(cstring(path))
  defer: destroySurface(surface)
  var alpha: uint8
  doAssert readSurfacePixel(surface, cint(place[0]), cint(place[1]), addr result.red,
                            addr result.green, addr result.blue, addr alpha)

suite "the window":
  let window = new GameWindow
  window[].open("test", openGameFiles(gameFolder).readGameFonts)
  discard window[].nextActions

  test "the mouse is where it is on the picture":
    pushMotion(480, 360)
    pushButton(eventMouseButtonDown, buttonLeft, 957, 717)
    pushButton(eventMouseButtonUp, buttonLeft, 5000, -5)
    let states = window[].nextActions.filterIt(it.kind == mouseAction).mapIt(it.mouse)
    check states == [MouseState(x: 320, y: 240), MouseState(x: 638, y: 478, buttons: {leftButton}),
                     MouseState(x: 639, y: 0)]

  test "keys reach the original by the codes it knows":
    pushKey(keyReturn)
    pushText("a*Z")
    pushKey(keyF11)
    let actions = window[].nextActions
    check actions.filterIt(it.kind == keyAction).mapIt(it.code) == [0x1C0D'u16, 0x61, 0x5A]
    check actions.countIt(it.kind == fullscreenAction) == 1

  test "a game controller is understood":
    pushGamepadButton(gamepadSouth, isDown = true)
    pushGamepadButton(gamepadSouth, isDown = false)
    pushStick(axisLeftX, int16.high)
    pushStick(axisLeftY, -int16.high)
    let actions = window[].nextActions
    check actions.mapIt(it.kind) == [gamepadPressed, gamepadReleased, stickMoved, stickMoved]
    check actions[0].button == padA
    check actions[3].stick == (1.0, -1.0)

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

    pushKey(keyF9)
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

  window[].close
