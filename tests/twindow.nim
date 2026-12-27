## The window without a screen: where clicks land on the picture, what keys mean, what is drawn.

import std/[os, sequtils, unittest]
import app/[player_action, sdl, window]
import host/[graphics_card, input]
import player

putEnv("SDL_VIDEO_DRIVER", "dummy")
putEnv("SDL_RENDER_DRIVER", "software")

{.push header: "<SDL3/SDL.h>".}
proc pushEvent(event: ptr Event): bool {.importc: "SDL_PushEvent".}
proc getWindows(count: ptr cint): ptr ptr Window {.importc: "SDL_GetWindows".}
proc getWindowId(window: ptr Window): uint32 {.importc: "SDL_GetWindowID".}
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

suite "the window":
  let window = new GameWindow
  window[].open("test")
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

  test "a picture is drawn in its colors":
    let picture = new Picture
    var palette: Palette
    palette[7] = Color(red: 200, green: 30, blue: 30)
    for pixel in picture[].mitems: pixel = 7
    window[].show(picture[], palette)
    let path = newFolder() / "picture.png"
    window[].savePicture(path)
    check getFileSize(path) > 0

  window[].close
