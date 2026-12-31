## A window without a screen, and events as the system sends them.

import std/[options, os]
import app/[sdl, window]
import ui/[areas, lettering, pictures]
from folders import newFolder

putEnv("SDL_VIDEO_DRIVER", "dummy")
putEnv("SDL_RENDER_DRIVER", "software")
# The stick of a real controller trembles, and what it says would mix with what the tests say.
putEnv("SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT", "0x0000/0x0000")

const usualPlace* = area(32, 24, 960, 720) ## on a screen of 1024x768, which is no real one

proc openUsual*(window: ref GameWindow) =
  window[].open("test", readGameFonts(), kept = some(usualPlace))

proc onlyWindow*(): uint32 =
  ## The number of the window that these events belong to.
  var count: cint
  let windows = getWindows(count)
  defer: sdlFree(windows)
  getWindowID(windows[0])

proc pushMotion*(x, y: float) =
  var event: Event
  event.`type` = EVENT_MOUSE_MOTION
  event.motion.windowID = onlyWindow()
  event.motion.x = x
  event.motion.y = y
  discard pushEvent(event)

proc pushWheel*(y: float) =
  ## The wheel of the mouse, with `y` as the system counts: more than none is up.
  var event: Event
  event.`type` = EVENT_MOUSE_WHEEL
  event.wheel.windowID = onlyWindow()
  event.wheel.y = y
  discard pushEvent(event)

proc pushChange*(kind: EventType) =
  ## Something about the window itself.
  var event: Event
  event.`type` = kind
  event.window.windowID = onlyWindow()
  discard pushEvent(event)

proc pushExposure*(isHeld: bool) =
  ## The system asks for what the window shows, as it does again and again while an edge is held.
  var event: Event
  event.`type` = EVENT_WINDOW_EXPOSED
  event.window.windowID = onlyWindow()
  event.window.data1 = int32(isHeld)
  discard pushEvent(event)

proc pushTouch*(kind: EventType; x, y: float; finger = 1) =
  ## A finger, at a place of the usual window.
  var event: Event
  event.`type` = kind
  (event.tfinger.touchID, event.tfinger.fingerID) = (TouchID(1), FingerID(finger))
  event.tfinger.windowID = onlyWindow()
  (event.tfinger.x, event.tfinger.y) = (x / usualPlace.width.float, y / usualPlace.height.float)
  discard pushEvent(event)

proc pushButton*(kind: EventType; button: uint8; x, y: float) =
  var event: Event
  event.`type` = kind
  event.button.button = button
  event.button.down = kind == EVENT_MOUSE_BUTTON_DOWN
  event.button.windowID = onlyWindow()
  event.button.x = x
  event.button.y = y
  discard pushEvent(event)

proc pushKey*(key: uint32; isDown = true; isRepeated = false) =
  var event: Event
  event.`type` = if isDown: EVENT_KEY_DOWN else: EVENT_KEY_UP
  event.key.key = key
  (event.key.down, event.key.repeat) = (isDown, isRepeated)
  discard pushEvent(event)

proc pushLetter*(key: Scancode; modifiers = 0'u32) =
  ## A key as the system sends it when nobody types a text.
  var event: Event
  event.`type` = EVENT_KEY_DOWN
  (event.key.scancode, event.key.`mod`, event.key.down) = (key, Keymod(modifiers), true)
  event.key.key = getKeyFromScancode(key, Keymod(modifiers), true)
  discard pushEvent(event)

proc pushText*(text: cstring) =
  var event: Event
  event.`type` = EVENT_TEXT_INPUT
  event.text.text = text
  discard pushEvent(event)

proc pushGamepadButton*(button: sdl3.GamepadButton; isDown: bool) =
  var event: Event
  event.`type` = if isDown: EVENT_GAMEPAD_BUTTON_DOWN else: EVENT_GAMEPAD_BUTTON_UP
  event.gbutton.button = uint8(button)
  event.gbutton.down = isDown
  discard pushEvent(event)

proc pushStick*(axis: GamepadAxis; value: int16) =
  var event: Event
  event.`type` = EVENT_GAMEPAD_AXIS_MOTION
  event.gaxis.axis = uint8(axis)
  event.gaxis.value = value
  discard pushEvent(event)

proc colorAt*(window: var GameWindow; place: (int, int)): Color =
  ## The color of a pixel of the window, in a picture that it saves.
  window.refresh
  let path = newFolder() / "picture.png"
  window.savePicture(path)
  let surface = loadPNG(cstring(path))
  defer: destroySurface(surface)
  var alpha: uint8
  doAssert readSurfacePixel(surface, cint(place[0]), cint(place[1]), result.red,
                            result.green, result.blue, alpha)
