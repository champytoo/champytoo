## A glow around what a controller has selected, as its pointer is small.
##
## A dark shadow lies below the light, so that it can be seen on pages of any color.

import std/math
import ../ui/areas
import sdl

const
  light = FColor(r: 1, g: 0.84, b: 0.38, a: 0.95)
  shadow = FColor(r: 0, g: 0, b: 0, a: 0.75)
  # How far they reach, in the original's pixels:
  rim = 0.7 ## where the light is still full
  dimWidth = 2.4 ## where it has become dim
  (lightWidth, shadowWidth) = (5.5, 8.0)
  dimness = 0.42 ## what is left of the light there
  steps = 6 ## of each round corner

func outline(area: Area; distance: float): seq[FPoint] =
  ## The way around an area, that far from it, with round corners.
  let (left, top) = (area.x.float, area.y.float)
  let (right, bottom) = (left + area.width.float, top + area.height.float)
  result = @[]
  for i, (x, y) in [(right, bottom), (left, bottom), (left, top), (right, top)]:
    for step in 0 .. steps:
      let angle = (i.float + step / steps) * PI / 2
      result.add FPoint(x: x + distance * cos(angle), y: y + distance * sin(angle))

func faded(color: FColor; rest = 0.0): FColor =
  ## The same color with only a part of its strength.
  FColor(r: color.r, g: color.g, b: color.b, a: color.a * rest)

proc paintBand(renderer: Renderer; area: Area; start, finish: float;
               startColor, finishColor: FColor) =
  ## Paint what lies between two distances from an area.
  var corners: seq[Vertex]
  let (inner, outer) = (area.outline(start), area.outline(finish))
  for i in 0 .. inner.len:
    corners.add Vertex(position: inner[i mod inner.len], color: startColor)
    corners.add Vertex(position: outer[i mod outer.len], color: finishColor)
  var order: seq[cint]
  for i in 0 ..< corners.len - 2: order.add [cint(i), cint(i + 1), cint(i + 2)]
  ensure renderGeometry(renderer, nil, addr corners[0], cint(corners.len), addr order[0],
                        cint(order.len))

proc paintGlow*(renderer: Renderer; area: Area) =
  ## Paint it in the window, at a place of the original's picture. The area itself stays as it is.
  ## The light fades quickly at first and then slowly, as real light does.
  let dimLight = light.faded(dimness)
  ensure setRenderDrawBlendMode(renderer, BLENDMODE_BLEND)
  renderer.paintBand(area, rim, shadowWidth, shadow, shadow.faded)
  renderer.paintBand(area, 0, rim, light, light)
  renderer.paintBand(area, rim, dimWidth, light, dimLight)
  renderer.paintBand(area, dimWidth, lightWidth, dimLight, light.faded)
  ensure setRenderDrawBlendMode(renderer, BLENDMODE_NONE)
