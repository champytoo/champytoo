## Show a picture smaller than it was painted, without its thin lines getting darker.
##
## Between two whole steps, such as 1067 pixels for the 640 of the original, the painter paints at
## the next larger one, and each pixel of the window is a mixture of up to four or nine. Mixed by
## the numbers that colors are stored as, light letters on a dark page lose a tenth of their light,
## and unevenly. A small program for the graphics card mixes them as light instead. Without it, the
## renderer mixes the colors by their numbers.

import graphics_programs, sdl

type
  Shrinker* = object
    program: GraphicsProgram
  Strength* = range[0.0 .. 1.0]
    ## How far colors are mixed as light: 1 loses none, and with less edges are a little sharper.
  Settings = object
    ## As in `shaders/shrink.hlsl`.
    strength: cfloat

proc newShrinker*(renderer: Renderer; strength: Strength = 1): Shrinker =
  result = Shrinker(program: renderer.newGraphicsProgram(shrinkProgram))
  if result.program.works: result.program.set Settings(strength: strength)

func mixesLight*(shrinker: Shrinker): bool = shrinker.program.works
  ## Can it mix colors as light at all?

proc draw*(shrinker: Shrinker; picture: Texture) =
  ## Draw a picture that fills the window, or whatever is drawn in now.
  ensure setTextureScaleMode(picture, SCALEMODE_LINEAR)
  shrinker.program.draw(picture)
  ensure setTextureScaleMode(picture, SCALEMODE_PIXELART)

proc close*(shrinker: var Shrinker) = shrinker.program.close
  ## Before its renderer is.
