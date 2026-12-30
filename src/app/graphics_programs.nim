## What the graphics card is given: small programs that it runs for each pixel, and pictures.

import ../ui/[areas, pictures]
import sdl

# --- Textures ---
# These are pictures in the memory of the graphics card.

func toPixel*(color: Color): uint32 =
  ## An opaque pixel of this color.
  0xFF000000'u32 or (color.red.uint32 shl 16) or (color.green.uint32 shl 8) or color.blue.uint32

func toRect*(area: Area; scale = 1): FRect =
  ## A part of the original's picture, with `scale` pixels for each of its own.
  FRect(x: cfloat(area.x * scale), y: cfloat(area.y * scale), w: cfloat(area.width * scale),
        h: cfloat(area.height * scale))

proc newTexture*(renderer: Renderer; width, height: int; access = TEXTUREACCESS_STATIC;
                 scaling = SCALEMODE_PIXELART): Texture =
  ## A texture with nothing in it yet. Drawing it replaces what was there.
  result = createTexture(renderer, PIXELFORMAT_ARGB8888, access, cint(width), cint(height))
  ensure result != nil
  ensure setTextureScaleMode(result, scaling)
  ensure setTextureBlendMode(result, BLENDMODE_NONE)

proc fill*(texture: Texture; pixels: openArray[uint32]; width: int) =
  ## Give a texture its pixels, row by row.
  ensure updateTexture(texture, nil, cast[ptr uint8](addr pixels[0]), cint(width * sizeof(uint32)))

# --- Programs ---
# Such a small program is also called a shader. They are written in `shaders/*.hlsl`, and
# `tools/assets/compile_shaders.sh` compiles them for each kind of card: Metal on Macs, Vulkan on
# Linux, and Direct3D 12 on Windows, where SDL takes Vulkan if there is no other. Where none of
# these is there, everything works without programs.

type
  CompiledProgram = object
    ## One program for all kinds of cards.
    metal, vulkan, direct3D: string
    hasSettings: bool ## Does it have to be given some?
  GraphicsProgram* = object
    renderer: Renderer
    shader: GPUShader ## none where the graphics card does not take it
    state: GPURenderState ## to draw with the program

const
  shrinkProgram* = CompiledProgram(metal: staticRead("shaders/shrink.metal"),
                                   vulkan: staticRead("shaders/shrink.spv"),
                                   direct3D: staticRead("shaders/shrink.dxil"))
  monitorProgram* = CompiledProgram(metal: staticRead("shaders/monitor.metal"),
                                    vulkan: staticRead("shaders/monitor.spv"),
                                    direct3D: staticRead("shaders/monitor.dxil"),
                                    hasSettings: true)

proc newProgramRenderer*(window: Window): Renderer =
  ## A renderer that can use such programs, or else the usual one. The player's own choice, in
  ## `SDL_RENDER_DRIVER`, comes before both.
  discard setHint(HINT_RENDER_DRIVER, "gpu")
  result = createRenderer(window, nil)
  if result == nil:
    discard resetHint(HINT_RENDER_DRIVER)
    result = createRenderer(window, nil)
  ensure result != nil

proc newShader(device: GPUDevice; program: CompiledProgram): GPUShader =
  ## Metal compiles the program itself, and calls its beginning by another name.
  let formats = getGPUShaderFormats(device)
  let (code, format, entry) =
    if (formats and GPU_SHADERFORMAT_MSL) != 0:
      (program.metal, GPU_SHADERFORMAT_MSL, "main0")
    elif (formats and GPU_SHADERFORMAT_DXIL) != 0:
      (program.direct3D, GPU_SHADERFORMAT_DXIL, "main")
    elif (formats and GPU_SHADERFORMAT_SPIRV) != 0:
      (program.vulkan, GPU_SHADERFORMAT_SPIRV, "main")
    else: return nil
  var description = GPUShaderCreateInfo(
    code_size: csize_t(code.len), code: cast[ptr UncheckedArray[uint8]](cstring(code)),
    entrypoint: cstring(entry), format: uint32(format), stage: GPU_SHADERSTAGE_FRAGMENT,
    num_samplers: 1, num_uniform_buffers: uint32(program.hasSettings))
  createGPUShader(device, addr description)

proc canDraw(renderer: Renderer; state: GPURenderState): bool =
  ## Does the graphics card take a program together with SDL's own? That only shows when something
  ## is drawn. If it does not, SDL leaves an error but goes on, and the window would stay black.
  let (picture, target) = (newTexture(renderer, 1, 1),
                           newTexture(renderer, 1, 1, TEXTUREACCESS_TARGET))
  let before = getRenderTarget(renderer)
  ensure setRenderTarget(renderer, target)
  ensure setGPURenderState(renderer, state)
  ensure renderTexture(renderer, picture, nil, nil)
  ensure setGPURenderState(renderer, nil)
  discard clearError()
  ensure flushRenderer(renderer)
  result = $getError() == ""
  ensure setRenderTarget(renderer, before)
  destroyTexture(target)
  destroyTexture(picture)

proc newGraphicsProgram*(renderer: Renderer; program: CompiledProgram): GraphicsProgram =
  ## It does nothing if the graphics card does not take it.
  result = GraphicsProgram(renderer: renderer)
  let device = getGPURendererDevice(renderer)
  if device == nil: return
  result.shader = device.newShader(program)
  if result.shader == nil: return
  var description = GPURenderStateCreateInfo(fragment_shader: result.shader)
  result.state = createGPURenderState(renderer, addr description)
  if result.state != nil and not renderer.canDraw(result.state):
    destroyGPURenderState(result.state)
    result.state = nil

func works*(program: GraphicsProgram): bool = program.state != nil

proc set*[T: object](program: GraphicsProgram; settings: T) =
  ## Give a program that works what it calls its `Settings`.
  var settings = settings
  ensure setGPURenderStateFragmentUniforms(program.state, 0, addr settings,
                                           uint32(sizeof(settings)))

proc draw*(program: GraphicsProgram; picture: Texture; area: ptr FRect = nil) =
  ## Draw a picture with the program, or without it if it does not work. It fills an area, or
  ## all that is drawn in now.
  let renderer = program.renderer
  if program.works: ensure setGPURenderState(renderer, program.state)
  ensure renderTexture(renderer, picture, nil, area)
  if program.works: ensure setGPURenderState(renderer, nil)

proc close*(program: var GraphicsProgram) =
  ## Before its renderer is.
  if program.state != nil: destroyGPURenderState(program.state)
  if program.shader != nil:
    releaseGPUShader(getGPURendererDevice(program.renderer), program.shader)
  program = GraphicsProgram(renderer: program.renderer)
