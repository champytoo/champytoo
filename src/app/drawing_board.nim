## Where the pages are drawn, as commands for a painter, before the window gets them.

import std/[options, tables]
import ../sim/calendar
import ../ui/[areas, colors, draw_commands, page, pictures]
import exchange, photos

# --- Commands ---
# What to paint for each thing on a page.

const
  dashes = [0xF0F0'u16, 0x0F0F] ## the second ones are where the first ones have gaps
  heldPlace = 1000 ## where it is kept how a button looks while it is held; pages have lower numbers

func line(x, y, toX, toY: int; color: PaletteColor; pattern = wholeLine): DrawCommand =
  DrawCommand(kind: lineCommand, x: x, y: y, toX: toX, toY: toY, color: uint8(color),
              pattern: pattern)

func toCommand*(stroke: Stroke; pitch: PixelPicture): DrawCommand =
  ## One thing to draw on the page.
  case stroke.kind
  of fillStroke: DrawCommand(kind: fillCommand, box: stroke.area, color: uint8(stroke.color))
  of shadeStroke: DrawCommand(kind: shadeCommand, box: stroke.area, color: shadeStep)
  of lineStroke:
    line(stroke.x, stroke.y, stroke.toX, stroke.toY, stroke.color,
         if stroke.isDashed: dashes[0] else: wholeLine)
  of textStroke:
    DrawCommand(kind: textCommand, textX: stroke.textX, textY: stroke.textY,
                text: stroke.text, size: stroke.size, leastRoom: stroke.leastRoom,
                color: uint8(stroke.color))
  of pictureStroke:
    case stroke.picture
    of pitchPicture:
      var picture = pitch
      (picture.area.x, picture.area.y) = (stroke.pictureX, stroke.pictureY)
      DrawCommand(kind: pictureCommand, picture: picture, isPhoto: true)
  of keepStroke: DrawCommand(kind: keepCommand, part: stroke.part, place: stroke.number)
  of putBackStroke: DrawCommand(kind: putBackCommand, part: stroke.part, place: stroke.number)

func pressCommands(area: Area; box: BoxColor): seq[DrawCommand] =
  ## Let a button look pressed: what is on it moves to the lower right, and the light comes from
  ## there. How it looked is kept for `releaseCommands`.
  let (left, top) = (area.x + 1, area.y + 1)
  let (right, bottom) = (area.x + area.width - 1, area.y + area.height - 2)
  let color = if box.isGlass: glassEdges else: box.color
  let shadow = color.darken(2)
  let face = area(left, top, right - left - 1, bottom - top - 1)
  result.add DrawCommand(kind: keepCommand, part: area, place: heldPlace)
  for (x, y, toX, toY) in [(left, bottom, left, top), (left, top, right, top),
                           (right, top, right, bottom), (right, bottom, left, bottom),
                           (right - 1, top + 1, right - 1, bottom - 1),
                           (right - 1, bottom - 1, left + 1, bottom - 1)]:
    result.add line(x, y, toX, toY, color)
  result.add DrawCommand(kind: keepCommand, part: face, place: heldPlace + 1)
  result.add DrawCommand(kind: putBackCommand, place: heldPlace + 1,
                         part: area(face.x + 2, face.y + 2, face.width, face.height))
  for (x, y, toX, toY) in [(left, bottom, left, top), (left, top, right, top),
                           (left + 1, bottom - 1, left + 1, top + 1),
                           (left + 1, top + 1, right - 1, top + 1)]:
    result.add line(x, y, toX, toY, shadow)

func releaseCommand(area: Area): DrawCommand =
  ## Let a button look as before it was pressed.
  DrawCommand(kind: putBackCommand, part: area, place: heldPlace)

func outline*(area: Area; isOdd: bool): seq[DrawCommand] =
  ## The dashed edge of what is dragged, on the screen and not on the page. It moves like ants.
  let (left, top) = (max(area.x, 0), max(area.y, 0))
  let right = min(left + area.width, pictureWidth) - 1
  let bottom = min(top + area.height, pictureHeight) - 1
  result = @[]
  for (x, y, toX, toY) in [(left, top, left, bottom), (left, bottom, right, bottom),
                           (right, bottom, right, top), (right, top, left, top)]:
    result.add line(x, y, toX, toY, paleGray, dashes[ord(isOdd)])
    result[^1].canvas = shownScreen

# --- Drawing board ---

type DrawingBoard* = object
  exchange: Exchange
  photos*: Photos
  palette: Palette ## those colors told last
  shownPhoto: string ## the file of the one behind the page before
  kept: Table[int, Area] ## the parts of the page that are remembered, by their numbers
  outline: Option[Area] ## of what is dragged
  isOdd: bool ## the outline changes with each step
  hasNews: bool ## since the last whole picture

const
  arrowRows = ["kk.........", "kWWk.......", ".kWWWk.....", ".kWWWWWk...", "..kWWWWWWk.",
               "..kWWWWWWk.", "...kWWWk...", "...kWWkWk..", "....kk.kWk.", "....kk..kWk",
               ".........kk"]
  footballRows = ["...dcsac...", ".dksWWWskd.", ".kkWWWWskk.", "ckaWsksWakd", "aWWakkkasWc",
                  "sWskkkkksWd", "aWWakkkassd", "dasWssssaad", ".kkssssakk.", ".dkcaaackd.",
                  "...dkkkd..."]

func toShape(rows: openArray[string]): string =
  ## Each letter is a color, and through the dots the page can be seen.
  result = ""
  for row in rows:
    for letter in row:
      result.add case letter
        of 'k': char(black)
        of 'd': char(darkGray)
        of 'c': char(gray)
        of 'a': char(paleGray)
        of 's': char(silver)
        of 'W': char(white)
        else: '\0'

proc draw(board: var DrawingBoard; command: sink DrawCommand) =
  board.exchange.draw(command)
  board.hasNews = true

proc newDrawingBoard*(exchange: Exchange; photos: Photos): DrawingBoard =
  result = DrawingBoard(exchange: exchange, photos: photos)
  result.draw DrawCommand(kind: pointerShapeCommand,
                          shapes: [arrow: arrowRows.toShape, football: footballRows.toShape])

proc beginPage*(board: var DrawingBoard; photo: Photo; today: Option[Date]; fades = false) =
  ## Begin a new page with nothing but the photo behind it. It `fades` in if that is another one.
  board.photos.choose(photo, today)
  let shown = board.photos.load
  if fades and board.photos.current != board.shownPhoto:
    board.draw DrawCommand(kind: fadeCommand)
  board.shownPhoto = board.photos.current
  if shown.palette != board.palette:
    board.palette = shown.palette
    board.draw DrawCommand(kind: paletteCommand, palette: shown.palette)
  board.draw DrawCommand(kind: pictureCommand, picture: shown.picture, isPhoto: true)
  board.kept.clear

proc add*(board: var DrawingBoard; strokes: seq[Stroke]) =
  ## Draw something on the page. A part is put back where it was, if it was kept at all.
  for stroke in strokes:
    var stroke = stroke
    if stroke.kind == keepStroke: board.kept[stroke.number] = stroke.part
    elif stroke.kind == putBackStroke:
      if stroke.number notin board.kept: continue
      stroke.part = board.kept[stroke.number]
    let pitch = if stroke.kind == pictureStroke: board.photos.loadPitch else: PixelPicture()
    board.draw stroke.toCommand(pitch)

func forget*(board: var DrawingBoard; number: int) = board.kept.del(number)
  ## This part does not have to be remembered any longer.

proc press*(board: var DrawingBoard; button: Target) =
  ## Let a button look pressed.
  for command in pressCommands(button.area, button.box.get): board.draw command

proc release*(board: var DrawingBoard; button: Target) = board.draw releaseCommand(button.area)

proc drag*(board: var DrawingBoard; outline: Option[Area]) =
  ## Show where something is that is dragged, until there is no such thing any more.
  if outline == board.outline: return
  board.outline = outline
  board.isOdd = not board.isOdd
  board.hasNews = true

proc finish*(board: var DrawingBoard) =
  ## Bring the page to the screen as it is now, if there is anything new. The window gets it when
  ## the exchange is told that the picture is finished.
  if not board.hasNews: return
  board.draw DrawCommand(kind: showCommand, canvas: shownScreen)
  if board.outline.isSome:
    for line in outline(board.outline.get, board.isOdd): board.draw line
  board.hasNews = false
