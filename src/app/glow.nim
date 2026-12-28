## A glow around what a controller has selected, as its pointer is small.
##
## A dark shadow lies below the light, so that it can be seen on pages of any color.

import std/math
import ../ui/areas
import sdl

const
  light = FColor(r: 1, g: 0.95, b: 0.55, a: 0.95)
  shadow = FColor(r: 0, g: 0, b: 0, a: 0.75)
  (lightWidth, shadowWidth) = (6.0, 11.0) ## in the original's pixels
  rim = 1.5 ## where the light is still full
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

func faded(color: FColor): FColor = FColor(r: color.r, g: color.g, b: color.b)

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
  ensure setRenderDrawBlendMode(renderer, BLENDMODE_BLEND)
  renderer.paintBand(area, 0, shadowWidth, shadow, shadow.faded)
  renderer.paintBand(area, 0, rim, light, light)
  renderer.paintBand(area, rim, lightWidth, light, light.faded)
  ensure setRenderDrawBlendMode(renderer, BLENDMODE_NONE)
