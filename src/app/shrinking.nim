## Show a picture smaller than it was painted, without its thin lines getting darker.
##
## Between two whole steps, such as 1067 pixels for the 640 of the original, the painter paints at
## the next larger one, and each pixel of the window is a mixture of up to four or nine. Mixed by
## the numbers that colors are stored as, light letters on a dark page lose a tenth of their light,
## and unevenly. A small program for the graphics card mixes them as light instead.
##
## So far the program exists for Macs only (Metal). Vulkan, for Linux and the Steam Deck, needs it
## compiled. Elsewhere the renderer mixes the colors by their numbers.

import sdl

type
  Shrinker* = object
    renderer: Renderer
    program: GPUShader ## none where the graphics card does not take it
    mixing: GPURenderState ## to draw with the program
  Strength* = range[0.0 .. 1.0]
    ## How far colors are mixed as light: 1 loses none, and with less edges are a little sharper.

const
  metalProgram = """
#include <metal_stdlib>
using namespace metal;

struct Place { float4 color [[user(locn0)]]; float2 inPicture [[user(locn1)]]; };

static float3 toLight(float3 color) {
  return select(pow((color + 0.055) / 1.055, 2.4), color / 12.92, color <= 0.04045);
}

static float3 toColor(float3 light) {
  return select(1.055 * pow(light, 1.0 / 2.4) - 0.055, light * 12.92, light <= 0.0031308);
}

// Each pixel of the window covers a small area of the picture. Every pixel there counts for as much
// of it as it takes up.
fragment float4 shrink(Place place [[stage_in]], constant float &strength [[buffer(0)]],
                       texture2d<float> picture [[texture(0)]], sampler unused [[sampler(0)]]) {
  float2 size = float2(picture.get_width(), picture.get_height());
  float2 covered = max(fwidth(place.inPicture) * size, 0.0001);
  float2 first = place.inPicture * size - covered / 2, last = first + covered;
  float3 color = 0, light = 0;
  float all = 0;
  for (int y = int(floor(first.y)); y < int(ceil(last.y)); y++)
    for (int x = int(floor(first.x)); x < int(ceil(last.x)); x++) {
      float2 part = max(min(last, float2(x + 1, y + 1)) - max(first, float2(x, y)), 0.0);
      float weight = part.x * part.y;
      int2 inside = clamp(int2(x, y), int2(0), int2(size) - 1);
      float3 found = picture.read(uint2(inside)).rgb;
      color += weight * found;
      light += weight * toLight(found);
      all += weight;
    }
  return float4(mix(color / all, toColor(light / all), strength), 1);
}
"""

proc newProgramRenderer*(window: Window): Renderer =
  ## A renderer that can use such programs, or else the usual one. The player's own choice, in
  ## `SDL_RENDER_DRIVER`, comes before both.
  discard setHint(HINT_RENDER_DRIVER, "gpu")
  result = createRenderer(window, nil)
  if result == nil:
    discard resetHint(HINT_RENDER_DRIVER)
    result = createRenderer(window, nil)
  ensure result != nil

proc newProgram(renderer: Renderer): GPUShader =
  let device = getGPURendererDevice(renderer)
  if device == nil or (getGPUShaderFormats(device) and GPU_SHADERFORMAT_MSL) == 0: return nil
  var description = GPUShaderCreateInfo(
    code_size: csize_t(metalProgram.len),
    code: cast[ptr UncheckedArray[uint8]](cstring(metalProgram)), entrypoint: "shrink",
    format: uint32(GPU_SHADERFORMAT_MSL), stage: GPU_SHADERSTAGE_FRAGMENT, num_samplers: 1,
    num_uniform_buffers: 1)
  result = createGPUShader(device, addr description)
  ensure result != nil

proc newShrinker*(renderer: Renderer; strength: Strength = 1): Shrinker =
  ## Without such a program, colors are mixed by their numbers.
  result = Shrinker(renderer: renderer, program: renderer.newProgram)
  if result.program == nil: return
  var state = GPURenderStateCreateInfo(fragment_shader: result.program)
  result.mixing = createGPURenderState(renderer, addr state)
  ensure result.mixing != nil
  var number = cfloat(strength)
  ensure setGPURenderStateFragmentUniforms(result.mixing, 0, addr number, uint32(sizeof(number)))

func mixesLight*(shrinker: Shrinker): bool = shrinker.mixing != nil
  ## Can it mix colors as light at all?

proc draw*(shrinker: Shrinker; picture: Texture) =
  ## Draw a picture that fills the window, or whatever is drawn in now.
  let renderer = shrinker.renderer
  ensure setTextureScaleMode(picture, SCALEMODE_LINEAR)
  if shrinker.mixesLight: ensure setGPURenderState(renderer, shrinker.mixing)
  ensure renderTexture(renderer, picture, nil, nil)
  if shrinker.mixesLight: ensure setGPURenderState(renderer, nil)
  ensure setTextureScaleMode(picture, SCALEMODE_PIXELART)

proc close*(shrinker: var Shrinker) =
  ## Before its renderer is.
  if not shrinker.mixesLight: return
  destroyGPURenderState(shrinker.mixing)
  releaseGPUShader(getGPURendererDevice(shrinker.renderer), shrinker.program)
  shrinker.mixing = nil
