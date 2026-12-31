## Paint pages at the window's own resolution, with their letters and lines.

import std/[math, tables, unicode]
import ../io/fonts
import ../ui/[areas, draw_commands, lettering, pictures]
import graphics_programs, sdl

# --- Letter sheets ---
# Write in the game's own fonts, pixel for pixel, at the window's resolution.

type LetterSheet = object
  ## All letters of a font, in rows.
  texture: Texture
  letters: Table[Rune, Area] ## where each is
  overhang, slantGap: int ## as in the font

const
  letterPixel = 0xFFFFFFFF'u32 ## white takes any color
  sheetWidth = 1024 ## All letters in one row would be too wide for some graphics cards.

proc newLetterSheet(renderer: Renderer; font: Font): LetterSheet =
  result.slantGap = font.slantGap
  result.overhang = font.overhang
  let rowHeight = font.height + font.overhang
  var (x, y) = (0, 0)
  for letter, character in font.characters:
    if x + character.width > sheetWidth: (x, y) = (0, y + rowHeight)
    result.letters[letter] = area(x, y, character.width, rowHeight)
    x += character.width
  let height = y + rowHeight
  var pixels = newSeq[uint32](sheetWidth * height)
  for letter, character in font.characters:
    let place = result.letters[letter]
    for pixel in character.pixels:
      pixels[(place.y + font.overhang + pixel.y) * sheetWidth + place.x + pixel.x] = letterPixel
  result.texture = newTexture(renderer, sheetWidth, height)
  result.texture.fill(pixels, sheetWidth)
  ensure setTextureBlendMode(result.texture, BLENDMODE_BLEND)

proc write*(sheet: LetterSheet; renderer: Renderer; text: string; x, y, leastRoom: int;
            color: Color; scale: int) =
  ## Write a text of the game, with `scale` pixels for each of the original's. No letter takes less
  ## than `leastRoom`.
  ensure setTextureColorMod(sheet.texture, color.red, color.green, color.blue)
  var left = x
  for letter, gap in text.lettersWithGaps(sheet.slantGap):
    let place = sheet.letters.findLetter(letter)
    if place.width > 0:
      let source = place.toRect
      let target = area(left, y - sheet.overhang, place.width, place.height).toRect(scale)
      ensure renderTexture(renderer, sheet.texture, addr source, addr target)
    left += max(place.width, leastRoom) + gap

# --- Line painter ---
# Paint lines as wide as one of the original's pixels, at the window's resolution.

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

proc paintLine(renderer: Renderer; line: DrawCommand; color: Color; scale: int) =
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

# --- Painter ---
# The pages come as the commands of `ui/draw_commands.nim`. Boxes and lines stay sharp, texts keep
# the pixels of the game's own fonts, and photos are smoothed.

type
  KeptPart = object
    ## How a part of the page or the screen looked.
    texture: Texture
    width, height: int ## in the original's pixels
  Painter* = object
    renderer: Renderer
    scale: int ## how many pixels stand for one of the original's, across and down
    sheets: array[TextSize, LetterSheet]
    palette: Palette
    canvases: array[Canvas, Texture]
    noted: Texture ## the screen with a note on it; none before there is one
    kept: Table[int, KeptPart]
    pointerShapes: array[PointerLook, string]
    pointers: array[PointerLook, Texture] ## none before their shapes are known

const
  shaded = 150'u8 ## of 255: how bright the original's darker colors are against the others

proc newCanvas(renderer: Renderer; width, height: int): Texture =
  ## A black texture that can be painted on.
  result = newTexture(renderer, width, height, TEXTUREACCESS_TARGET)
  ensure setRenderTarget(renderer, result)
  ensure setRenderDrawColor(renderer, 0, 0, 0, uint8.high)
  ensure renderClear(renderer)

proc newPainter*(renderer: Renderer; fonts: GameFonts; scale: int): Painter =
  ## A painter who has painted nothing yet.
  result = Painter(renderer: renderer, scale: scale)
  for size, sheet in result.sheets.mpairs: sheet = newLetterSheet(renderer, fonts[size])
  for canvas in result.canvases.mitems:
    canvas = newCanvas(renderer, scale * pictureWidth, scale * pictureHeight)
  ensure setRenderTarget(renderer, nil)

proc paintBox(painter: Painter; command: DrawCommand) =
  let color = painter.palette[command.color]
  let box = command.box.toRect(painter.scale)
  ensure setRenderDrawColor(painter.renderer, color.red, color.green, color.blue, uint8.high)
  ensure renderFillRect(painter.renderer, addr box)

proc paintShade(painter: Painter; command: DrawCommand) =
  ## Make a part darker.
  let box = command.box.toRect(painter.scale)
  ensure setRenderDrawBlendMode(painter.renderer, BLENDMODE_MOD)
  ensure setRenderDrawColor(painter.renderer, shaded, shaded, shaded, uint8.high)
  ensure renderFillRect(painter.renderer, addr box)
  ensure setRenderDrawBlendMode(painter.renderer, BLENDMODE_NONE)

proc keep(painter: var Painter; command: DrawCommand) =
  ## Remember how a part looks.
  let (part, scale) = (command.part, painter.scale)
  var kept = painter.kept.getOrDefault(command.place)
  if kept.texture == nil or kept.width != part.width or kept.height != part.height:
    if kept.texture != nil: destroyTexture(kept.texture)
    kept = KeptPart(width: part.width, height: part.height)
    kept.texture = newCanvas(painter.renderer, scale * part.width, scale * part.height)
    painter.kept[command.place] = kept
  let source = part.toRect(scale)
  ensure setRenderTarget(painter.renderer, kept.texture)
  ensure renderTexture(painter.renderer, painter.canvases[command.canvas], addr source, nil)

proc putBack(painter: Painter; command: DrawCommand) =
  ## The part is not known if it was kept before the page that was painted again.
  if command.place notin painter.kept: return
  let target = command.part.toRect(painter.scale)
  ensure renderTexture(painter.renderer, painter.kept[command.place].texture, nil, addr target)

proc newPictureTexture(painter: Painter; pixels: string; width: int; scaling: ScaleMode;
                       seeThrough = false): Texture =
  ## A texture of a picture in places of the palette, of which 0 can let through what is behind it.
  var colors: array[char, uint32]
  for i, color in painter.palette: colors[char(i)] = color.toPixel
  if seeThrough: colors['\0'] = 0
  var pixelColors = newSeqUninit[uint32](pixels.len)
  for i, pixel in pixels: pixelColors[i] = colors[pixel]
  result = newTexture(painter.renderer, width, pixels.len div width, scaling = scaling)
  result.fill(pixelColors, width)

proc paintPicture(painter: Painter; command: DrawCommand) =
  template picture: untyped = command.picture
  if picture.pixels.len == 0: return
  let scaling = if command.isPhoto: SCALEMODE_LINEAR else: SCALEMODE_PIXELART
  let texture = painter.newPictureTexture(picture.pixels, picture.area.width, scaling)
  let target = picture.area.toRect(painter.scale)
  ensure renderTexture(painter.renderer, texture, nil, addr target)
  destroyTexture(texture)

proc updatePointers(painter: var Painter) =
  ## Give the pointer its shapes in the colors of now.
  for look, shape in painter.pointerShapes:
    if shape.len == 0: continue
    if painter.pointers[look] != nil: destroyTexture(painter.pointers[look])
    painter.pointers[look] = painter.newPictureTexture(shape, pointerSize, SCALEMODE_PIXELART,
                                                       seeThrough = true)
    ensure setTextureBlendMode(painter.pointers[look], BLENDMODE_BLEND)

proc write(painter: Painter; command: DrawCommand) =
  painter.sheets[command.size].write(painter.renderer, command.text, command.textX, command.textY,
                                     command.leastRoom, painter.palette[command.color],
                                     painter.scale)

proc paint(painter: var Painter; command: DrawCommand; canvas: Texture) =
  ## Carry out one command.
  ensure setRenderTarget(painter.renderer, canvas)
  case command.kind
  of fillCommand: painter.paintBox(command)
  of shadeCommand: painter.paintShade(command)
  of lineCommand:
    painter.renderer.paintLine(command, painter.palette[command.color], painter.scale)
  of textCommand: painter.write(command)
  of pictureCommand: painter.paintPicture(command)
  of keepCommand: painter.keep(command)
  of putBackCommand: painter.putBack(command)
  of showCommand:
    ensure renderTexture(painter.renderer, painter.canvases[hiddenPage], nil, nil)
  of paletteCommand:
    painter.palette = command.palette[]
    painter.updatePointers
  of pointerShapeCommand:
    painter.pointerShapes = command.shapes
    painter.updatePointers
  of fadeCommand: discard # the window does it
  of pointerCommand: discard # the window knows better than the original where the pointer is

proc paint*(painter: var Painter; commands: seq[DrawCommand]) =
  ## Carry out commands in order.
  ensure setRenderDrawBlendMode(painter.renderer, BLENDMODE_NONE)
  for command in commands: painter.paint(command, painter.canvases[command.canvas])
  ensure setRenderTarget(painter.renderer, nil)

proc useScale*(painter: var Painter; scale: int; page: seq[DrawCommand]) =
  ## Paint with so many pixels for each of the original's from now on, and begin with this page.
  if scale == painter.scale: return
  painter.scale = scale
  for canvas in painter.canvases.mitems:
    destroyTexture(canvas)
    canvas = newCanvas(painter.renderer, scale * pictureWidth, scale * pictureHeight)
  if painter.noted != nil: destroyTexture(painter.noted)
  painter.noted = nil
  for part in painter.kept.values: destroyTexture(part.texture)
  painter.kept.clear
  painter.paint(page)

proc screen*(painter: Painter): Texture = painter.canvases[shownScreen]
  ## The finished picture.

proc screenWith*(painter: var Painter; note: seq[DrawCommand]): Texture =
  ## The finished picture with a note on it, which does not stay there.
  if painter.noted == nil:
    painter.noted = newCanvas(painter.renderer, painter.scale * pictureWidth,
                              painter.scale * pictureHeight)
  ensure setRenderTarget(painter.renderer, painter.noted)
  ensure renderTexture(painter.renderer, painter.canvases[shownScreen], nil, nil)
  for command in note: painter.paint(command, painter.noted)
  ensure setRenderTarget(painter.renderer, nil)
  painter.noted

proc drawPointer*(painter: Painter; look: PointerLook; x, y: float) =
  ## Draw the pointer in the window at a place of the original's picture.
  if painter.pointers[look] == nil: return
  let target = FRect(x: x, y: y, w: pointerSize, h: pointerSize)
  ensure renderTexture(painter.renderer, painter.pointers[look], nil, addr target)
