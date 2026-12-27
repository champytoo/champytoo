## Pictures in the memory of the graphics card.

import ../ui/[areas, pictures]
import sdl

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
