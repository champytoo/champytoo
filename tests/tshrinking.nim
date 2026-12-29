## A picture that is shown smaller keeps its light. Without a window, but with a graphics card.
##
## Needs nothing of the original.

import std/math
import app/[graphics_programs, monitor, sdl]
import suites

type Bright = tuple[red, green, blue: uint8]

const
  (paintedWidth, paintedHeight) = (1280, 960)
  (shownWidth, shownHeight) = (1067, 800) # on a Steam Deck
  letters: Bright = (220, 100, 30)

func light(value: uint8): float =
  ## How much light a stored number stands for.
  let share = float(value) / 255
  if share <= 0.04045: share / 12.92 else: pow((share + 0.055) / 1.055, 2.4)

proc paintStripes(renderer: Renderer): Texture =
  ## Black, with a bright line in every fourth place on the left, and all bright on the right.
  result = newTexture(renderer, paintedWidth, paintedHeight, TEXTUREACCESS_TARGET)
  ensure setRenderTarget(renderer, result)
  ensure setRenderDrawColor(renderer, 0, 0, 0, uint8.high)
  ensure renderClear(renderer)
  ensure setRenderDrawColor(renderer, letters.red, letters.green, letters.blue, uint8.high)
  for y in countup(0, paintedHeight - 1, 8):
    let line = FRect(x: 0, y: cfloat(y), w: paintedWidth / 2, h: 2)
    ensure renderFillRect(renderer, addr line)
  let box = FRect(x: paintedWidth / 2, y: 0, w: paintedWidth / 2, h: cfloat(paintedHeight))
  ensure renderFillRect(renderer, addr box)

proc shrink(renderer: Renderer; strength: Strength): tuple[light: float; box: Bright] =
  ## The red light of the lines and the color of the box when they are shown smaller.
  let picture = renderer.paintStripes
  let shown = newTexture(renderer, shownWidth, shownHeight, TEXTUREACCESS_TARGET)
  ensure setRenderTarget(renderer, shown)
  var shrinker = newShrinker(renderer, strength)
  shrinker.draw(picture)
  let surface = renderReadPixels(renderer, nil)
  ensure surface != nil
  var color: Bright
  var alpha: uint8
  for y in 0 ..< shownHeight:
    ensure readSurfacePixel(surface, 100, cint(y), color.red, color.green, color.blue, alpha)
    result.light += light(color.red) / float(shownHeight)
  ensure readSurfacePixel(surface, 900, 300, result.box.red, result.box.green, result.box.blue,
                          alpha)
  destroySurface(surface)
  shrinker.close
  destroyTexture(shown)
  destroyTexture(picture)

proc canMixLight(renderer: Renderer): bool =
  var shrinker = newShrinker(renderer)
  defer: shrinker.close
  shrinker.mixesLight

suite "a picture that is shown smaller":
  ensure init(INIT_VIDEO)
  let renderer = createGPURenderer(nil, nil)
  let isPossible = renderer != nil and renderer.canMixLight
  let painted = light(letters.red) / 4

  test "keeps the light of thin lines":
    if not isPossible: skip()
    else: check abs(renderer.shrink(strength = 1).light - painted) < 0.002
  test "loses some if colors are mixed by their numbers":
    if not isPossible: skip()
    else:
      let none = renderer.shrink(strength = 0).light
      let half = renderer.shrink(strength = 0.5).light
      check none < half
      check half < painted * 0.95
  test "keeps its colors":
    if not isPossible: skip()
    else:
      for strength in [0.0, 0.5, 1.0]: check renderer.shrink(strength).box == letters

  if renderer != nil: destroyRenderer(renderer)
  sdl.quit() # or the next suite in this program would go on with the real screen
