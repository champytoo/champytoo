## Paint lines as wide as one of the original's pixels, at the window's resolution.

import std/math
import ../ui/[areas, draw_commands, pictures]
import sdl, textures

const patternSize = 16

func dashes(line: DrawCommand): seq[Area] =
  ## The parts of a straight line that its pattern does not leave out, in the original's pixels.
  let isAcross = line.y == line.toY
  let (first, last) = if isAcross: (min(line.x, line.toX), max(line.x, line.toX))
                      else: (min(line.y, line.toY), max(line.y, line.toY))
  var length = 0
  result = @[]
  for at in first .. last + 1:
    let isInk = at <= last and (line.pattern and (1'u16 shl floorMod(at, patternSize))) != 0
    if isInk: inc length
    elif length > 0:
      let start = at - length
      result.add if isAcross: area(start, line.y, length, 1) else: area(line.x, start, 1, length)
      length = 0

func slantedLine(line: DrawCommand; color: Color; scale: int): array[8, Vertex] =
  ## The corners of a slanted line: four at each end, across it. The outer ones cannot be seen, so
  ## that the edges are smooth. The ends go on for half a pixel, to the edges of the last ones.
  let middle = 0.5 ## of a pixel
  let (startX, startY) = ((line.x.float + middle) * scale.float,
                          (line.y.float + middle) * scale.float)
  let (endX, endY) = ((line.toX.float + middle) * scale.float,
                      (line.toY.float + middle) * scale.float)
  let length = hypot(endX - startX, endY - startY)
  let (acrossX, acrossY) = ((startY - endY) / length, (endX - startX) / length)
  let half = scale / 2
  let (beyondX, beyondY) = (acrossY * half, -acrossX * half)
  result = default(array[8, Vertex])
  for i, (distance, alpha) in [(-half - 0.5, 0.0), (-half + 0.5, 1.0), (half - 0.5, 1.0),
                               (half + 0.5, 0.0)]:
    let ink = FColor(r: color.red.float / 255, g: color.green.float / 255,
                     b: color.blue.float / 255, a: alpha)
    for j, (x, y) in [(startX - beyondX, startY - beyondY), (endX + beyondX, endY + beyondY)]:
      result[2 * i + j] = Vertex(color: ink, position: FPoint(x: x + distance * acrossX,
                                                              y: y + distance * acrossY))

proc paintLine*(renderer: Renderer; line: DrawCommand; color: Color; scale: int) =
  ## With `scale` pixels for each of the original's.
  if line.x == line.toX or line.y == line.toY:
    ensure setRenderDrawColor(renderer, color.red, color.green, color.blue, uint8.high)
    for dash in line.dashes:
      let area = dash.toRect(scale)
      ensure renderFillRect(renderer, addr area)
  else:
    const triangles = [0.cint, 1, 2, 1, 2, 3, 2, 3, 4, 3, 4, 5, 4, 5, 6, 5, 6, 7]
    let corners = slantedLine(line, color, scale)
    ensure setRenderDrawBlendMode(renderer, BLENDMODE_BLEND)
    ensure renderGeometry(renderer, nil, addr corners[0], cint(corners.len), addr triangles[0],
                         cint(triangles.len))
    ensure setRenderDrawBlendMode(renderer, BLENDMODE_NONE)
