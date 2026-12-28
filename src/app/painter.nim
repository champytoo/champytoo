## Paint pages at the window's own resolution.
##
## They come as the commands of `ui/draw_commands.nim`. Boxes and lines stay sharp, texts keep the
## pixels of the game's own fonts, and photos are smoothed.

import std/tables
import ../ui/[areas, draw_commands, game_fonts, lettering, pictures]
import letter_sheets, line_painter, sdl, textures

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
    kept: Table[int, KeptPart]
    pointerShape: string
    pointer: Texture ## none before the original has shown one

const
  shaded = 150'u8 ## of 255: how bright the original's darker colors are against the others

proc newCanvas(renderer: Renderer; width, height: int): Texture =
  ## A black texture that can be painted on.
  result = newTexture(renderer, width, height, TEXTUREACCESS_TARGET)
  ensure setRenderTarget(renderer, result)
  ensure setRenderDrawColor(renderer, 0, 0, 0, uint8.high)
  ensure renderClear(renderer)

proc takeFonts(painter: var Painter; command: DrawCommand) =
  ## Write in other fonts than before, if there were any.
  for size, sheet in painter.sheets.mpairs:
    if sheet.isOpen: sheet.close
    sheet = newLetterSheet(painter.renderer, command.font(size))

proc newPainter*(renderer: Renderer; fonts: GameFonts; scale: int): Painter =
  ## A painter who has painted nothing yet.
  result = Painter(renderer: renderer, scale: scale)
  result.takeFonts(DrawCommand(kind: fontsCommand, fonts: @fonts))
  for canvas in result.canvases.mitems:
    canvas = newCanvas(renderer, scale * pictureWidth, scale * pictureHeight)
  ensure setRenderTarget(renderer, nil)

proc resize(painter: Painter; texture: var Texture; width, height: int) =
  ## Paint a texture again in the painter's scale. Without smoothing, all that has edges keeps them.
  let old = texture
  texture = newCanvas(painter.renderer, painter.scale * width, painter.scale * height)
  ensure renderTexture(painter.renderer, old, nil, nil)
  destroyTexture(old)

proc useScale*(painter: var Painter; scale: int) =
  ## Paint with so many pixels for each of the original's from now on, also what is there already.
  if scale == painter.scale: return
  painter.scale = scale
  for canvas in painter.canvases.mitems: painter.resize(canvas, pictureWidth, pictureHeight)
  for part in painter.kept.mvalues: painter.resize(part.texture, part.width, part.height)
  ensure setRenderTarget(painter.renderer, nil)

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

proc updatePointer(painter: var Painter) =
  ## Give the pointer its shape in the colors of now.
  if painter.pointerShape.len == 0: return
  if painter.pointer != nil: destroyTexture(painter.pointer)
  painter.pointer = painter.newPictureTexture(painter.pointerShape, pointerSize, SCALEMODE_PIXELART,
                                              seeThrough = true)
  ensure setTextureBlendMode(painter.pointer, BLENDMODE_BLEND)

proc write(painter: Painter; command: DrawCommand) =
  painter.sheets[command.size].write(painter.renderer, command.text, command.textX, command.textY,
                                     command.leastRoom, painter.palette[command.color],
                                     painter.scale)

proc paint(painter: var Painter; command: DrawCommand) =
  ## Carry out one command.
  ensure setRenderTarget(painter.renderer, painter.canvases[command.canvas])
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
    painter.palette = command.palette
    painter.updatePointer
  of pointerShapeCommand:
    painter.pointerShape = command.shape
    painter.updatePointer
  of fontsCommand: painter.takeFonts(command)
  of fadeCommand: discard # the window does it
  of pointerCommand: discard # the window knows better than the original where the pointer is

proc paint*(painter: var Painter; commands: seq[DrawCommand]) =
  ## Carry out commands in order.
  ensure setRenderDrawBlendMode(painter.renderer, BLENDMODE_NONE)
  for command in commands: painter.paint(command)
  ensure setRenderTarget(painter.renderer, nil)

proc screen*(painter: Painter): Texture = painter.canvases[shownScreen]
  ## The finished picture.

proc drawPointer*(painter: Painter; x, y: float) =
  ## Draw the pointer in the window at a place of the original's picture.
  if painter.pointer == nil: return
  let target = FRect(x: x, y: y, w: pointerSize, h: pointerSize)
  ensure renderTexture(painter.renderer, painter.pointer, nil, addr target)
