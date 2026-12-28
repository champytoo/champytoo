## Where the pages are drawn, before the window gets them to paint.

import std/[options, tables]
import ../io/game_files
import ../sim/calendar
import ../ui/[areas, colors, draw_commands, game_fonts, lettering, page, pictures]
import exchange, page_commands, photos

type DrawingBoard* = object
  exchange: Exchange
  photos*: Photos
  palette: Palette ## those colors told last
  shownPhoto: string ## the file of the one behind the page before
  kept: Table[int, Area] ## the parts of the page that are remembered, by their numbers
  outline: Option[Area] ## of what is dragged
  isOdd: bool ## the outline changes with each step
  hasNews: bool ## since the last whole picture

func pointerShape(): string =
  ## The arrow: `#` is black, `o` white, and through the rest the page can be seen.
  const rows = ["##.........", "#oo#.......", ".#ooo#.....", ".#ooooo#...", "..#oooooo#.",
                "..#oooooo#.", "...#ooo#...", "...#oo#o#..", "....##.#o#.", "....##..#o#",
                ".........##"]
  result = ""
  for row in rows:
    for dot in row:
      result.add case dot
        of '#': char(black)
        of 'o': char(white)
        else: '\0'

proc draw(board: var DrawingBoard; command: sink DrawCommand) =
  board.exchange.draw(command)
  board.hasNews = true

proc newDrawingBoard*(exchange: Exchange; photos: Photos): DrawingBoard =
  result = DrawingBoard(exchange: exchange, photos: photos)
  result.draw DrawCommand(kind: pointerShapeCommand, shape: pointerShape())

proc useFiles*(board: var DrawingBoard; files: GameFiles): Lettering =
  ## Take the photos and fonts from another copy of the game. Returns how wide the letters are now.
  board.photos.useFiles(files)
  let fonts = files.readGameFonts
  board.draw DrawCommand(kind: fontsCommand, fonts: @fonts)
  fonts.measure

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
  ## Hand the page to the window as it is now, if there is anything new.
  if not board.hasNews: return
  board.draw DrawCommand(kind: showCommand, canvas: shownScreen)
  if board.outline.isSome:
    for line in outline(board.outline.get, board.isOdd): board.draw line
  board.exchange.finishPicture
  board.hasNews = false
