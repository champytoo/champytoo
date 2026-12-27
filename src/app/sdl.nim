## The part of the SDL 3 library that the app uses, under its own names without the prefix.

{.passC: staticExec("pkg-config --cflags sdl3").}
{.passL: staticExec("pkg-config --libs sdl3").}
{.push header: "<SDL3/SDL.h>".}

type
  Window* {.importc: "SDL_Window", incompleteStruct.} = object
  Renderer* {.importc: "SDL_Renderer", incompleteStruct.} = object
  Texture* {.importc: "SDL_Texture", incompleteStruct.} = object
  Surface* {.importc: "SDL_Surface", incompleteStruct.} = object
  Cursor* {.importc: "SDL_Cursor", incompleteStruct.} = object
  EventType* = uint32
  KeyboardEvent* {.importc: "SDL_KeyboardEvent".} = object
    key*: uint32
    `mod`*: uint16
  TextInputEvent* {.importc: "SDL_TextInputEvent".} = object
    text*: cstring
  MouseMotionEvent* {.importc: "SDL_MouseMotionEvent".} = object
    windowID*: uint32
    x*, y*: cfloat
  MouseButtonEvent* {.importc: "SDL_MouseButtonEvent".} = object
    windowID*: uint32
    button*: uint8
    x*, y*: cfloat
  GamepadAxisEvent* {.importc: "SDL_GamepadAxisEvent".} = object
    axis*: uint8
    value*: int16
  GamepadButtonEvent* {.importc: "SDL_GamepadButtonEvent".} = object
    button*: uint8
    down*: bool
  GamepadDeviceEvent* {.importc: "SDL_GamepadDeviceEvent".} = object
    which*: uint32
  Rect* {.importc: "SDL_FRect".} = object
    x*, y*, w*, h*: cfloat
  Point* {.importc: "SDL_FPoint".} = object
    x*, y*: cfloat
  VertexColor* {.importc: "SDL_FColor".} = object
    r*, g*, b*, a*: cfloat ## 0 to 1
  Vertex* {.importc: "SDL_Vertex".} = object
    ## A corner of a triangle.
    position*: Point
    color*: VertexColor
  Event* {.importc: "SDL_Event", union.} = object
    `type`*: EventType
    key*: KeyboardEvent
    text*: TextInputEvent
    motion*: MouseMotionEvent
    button*: MouseButtonEvent
    gaxis*: GamepadAxisEvent
    gbutton*: GamepadButtonEvent
    gdevice*: GamepadDeviceEvent

const
  initVideo* = 0x20'u32
  initGamepad* = 0x2000'u32
  windowResizable* = 0x20'u64
  windowHighPixelDensity* = 0x2000'u64
  windowFullscreen* = 0x1'u64
  messageBoxError* = 0x10'u32
  letterbox* = 2.cint
  smooth* = 1.cint ## how to scale a texture
  pixelArt* = 2.cint
  formatArgb8888* = 0x16362004.cint
  accessStatic* = 0.cint
  accessStreaming* = 1.cint
  accessTarget* = 2.cint
  noBlending* = 0'u32
  blendByAlpha* = 1'u32
  blendByMultiplying* = 4'u32
  waitCursor* = 2.cint

  eventQuit* = 0x100'u32
  eventWindowFirst* = 0x202'u32 ## the first and last of those about the window itself
  eventWindowLast* = 0x21A'u32
  eventKeyDown* = 0x300'u32
  eventTextInput* = 0x303'u32
  eventMouseMotion* = 0x400'u32
  eventMouseButtonDown* = 0x401'u32
  eventMouseButtonUp* = 0x402'u32
  eventGamepadAxisMotion* = 0x650'u32
  eventGamepadButtonDown* = 0x651'u32
  eventGamepadButtonUp* = 0x652'u32
  eventGamepadAdded* = 0x653'u32
  eventGamepadRemoved* = 0x654'u32

  buttonLeft* = 1'u8
  buttonRight* = 3'u8
  gamepadSouth* = 0'u8
  gamepadEast* = 1'u8
  gamepadWest* = 2'u8
  gamepadStart* = 6'u8
  gamepadUp* = 11'u8
  gamepadDown* = 12'u8
  gamepadLeft* = 13'u8
  gamepadRight* = 14'u8
  axisLeftX* = 0'u8
  axisLeftY* = 1'u8
  keyReturn* = 0xD'u32
  keyKeypadEnter* = 0x40000058'u32
  keyEscape* = 0x1B'u32
  keyBackspace* = 0x8'u32
  keyF9* = 0x40000042'u32
  keyF11* = 0x40000044'u32
  keyF12* = 0x40000045'u32
  modifierAlt* = 0x300'u16

{.push cdecl.}
proc init*(flags: uint32): bool {.importc: "SDL_Init".}
proc quit*() {.importc: "SDL_Quit".}
proc getError*(): cstring {.importc: "SDL_GetError".}
proc free*(memory: pointer) {.importc: "SDL_free".}
proc getPrefPath*(organization, app: cstring): cstring {.importc: "SDL_GetPrefPath".}
proc showSimpleMessageBox*(flags: uint32; title, message: cstring; window: ptr Window): bool
  {.importc: "SDL_ShowSimpleMessageBox".}

proc createWindowAndRenderer*(title: cstring; width, height: cint; flags: uint64;
                              window: ptr ptr Window; renderer: ptr ptr Renderer): bool
  {.importc: "SDL_CreateWindowAndRenderer".}
proc destroyWindow*(window: ptr Window) {.importc: "SDL_DestroyWindow".}
proc destroyRenderer*(renderer: ptr Renderer) {.importc: "SDL_DestroyRenderer".}
proc setWindowMinimumSize*(window: ptr Window; width, height: cint): bool
  {.importc: "SDL_SetWindowMinimumSize".}
proc getWindowFlags*(window: ptr Window): uint64 {.importc: "SDL_GetWindowFlags".}
proc setWindowFullscreen*(window: ptr Window; on: bool): bool
  {.importc: "SDL_SetWindowFullscreen".}

proc setRenderVSync*(renderer: ptr Renderer; interval: cint): bool
  {.importc: "SDL_SetRenderVSync".}
proc setRenderLogicalPresentation*(renderer: ptr Renderer; width, height, mode: cint): bool
  {.importc: "SDL_SetRenderLogicalPresentation".}
proc convertEventToRenderCoordinates*(renderer: ptr Renderer; event: ptr Event): bool
  {.importc: "SDL_ConvertEventToRenderCoordinates".}
proc getRenderOutputSize*(renderer: ptr Renderer; width, height: ptr cint): bool
  {.importc: "SDL_GetRenderOutputSize".}
proc setRenderTarget*(renderer: ptr Renderer; texture: ptr Texture): bool
  {.importc: "SDL_SetRenderTarget".}
proc setRenderDrawColor*(renderer: ptr Renderer; red, green, blue, alpha: uint8): bool
  {.importc: "SDL_SetRenderDrawColor".}
proc setRenderDrawBlendMode*(renderer: ptr Renderer; mode: uint32): bool
  {.importc: "SDL_SetRenderDrawBlendMode".}
proc renderFillRect*(renderer: ptr Renderer; area: ptr Rect): bool
  {.importc: "SDL_RenderFillRect".}
proc renderGeometry*(renderer: ptr Renderer; texture: ptr Texture; vertices: ptr Vertex;
                     vertexCount: cint; indices: ptr cint; indexCount: cint): bool
  {.importc: "SDL_RenderGeometry".}
proc renderClear*(renderer: ptr Renderer): bool {.importc: "SDL_RenderClear".}
proc renderTexture*(renderer: ptr Renderer; texture: ptr Texture; source, target: ptr Rect): bool
  {.importc: "SDL_RenderTexture".}
proc renderPresent*(renderer: ptr Renderer): bool {.importc: "SDL_RenderPresent".}
proc renderReadPixels*(renderer: ptr Renderer; area: pointer): ptr Surface
  {.importc: "SDL_RenderReadPixels".}
proc savePng*(surface: ptr Surface; path: cstring): bool {.importc: "SDL_SavePNG".}
proc destroySurface*(surface: ptr Surface) {.importc: "SDL_DestroySurface".}

proc createTexture*(renderer: ptr Renderer; format, access, width, height: cint): ptr Texture
  {.importc: "SDL_CreateTexture".}
proc destroyTexture*(texture: ptr Texture) {.importc: "SDL_DestroyTexture".}
proc setTextureBlendMode*(texture: ptr Texture; mode: uint32): bool
  {.importc: "SDL_SetTextureBlendMode".}
proc setTextureColorMod*(texture: ptr Texture; red, green, blue: uint8): bool
  {.importc: "SDL_SetTextureColorMod".}
proc setTextureScaleMode*(texture: ptr Texture; mode: cint): bool
  {.importc: "SDL_SetTextureScaleMode".}
proc updateTexture*(texture: ptr Texture; area, pixels: pointer; pitch: cint): bool
  {.importc: "SDL_UpdateTexture".}

proc waitEventTimeout*(event: ptr Event; milliseconds: int32): bool
  {.importc: "SDL_WaitEventTimeout".}
proc pollEvent*(event: ptr Event): bool {.importc: "SDL_PollEvent".}
proc openGamepad*(id: uint32): pointer {.importc: "SDL_OpenGamepad".}
proc startTextInput*(window: ptr Window): bool {.importc: "SDL_StartTextInput".}
proc createSystemCursor*(id: cint): ptr Cursor {.importc: "SDL_CreateSystemCursor".}
proc setCursor*(cursor: ptr Cursor): bool {.importc: "SDL_SetCursor".}
proc showCursor*(): bool {.importc: "SDL_ShowCursor".}
proc hideCursor*(): bool {.importc: "SDL_HideCursor".}
{.pop.}
{.pop.}

type SdlError* = object of CatchableError

proc ensure*(worked: bool) =
  ## Raise the library's own message unless something worked.
  if not worked: raise newException(SdlError, $getError())
