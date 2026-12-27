## What the original draws, told as commands instead of pixels.
##
## The original draws everything on a hidden page with a few routines, and copies finished parts of
## it to the screen. Each of these steps becomes a command, so that somebody else can draw the same.

import std/[strutils, tables]
import ../ui/[areas, lettering]
import computer, graphics_card, guest_memory, layout, processor

type
  Canvas* = enum
    ## What can be drawn on.
    hiddenPage, shownScreen
  PixelPicture* = object
    ## A picture whose pixels are places in the palette.
    area*: Area ## where it goes
    pixels*: string
  DrawCommandKind* = enum
    fillCommand, lineCommand, textCommand, pictureCommand
    shadeCommand ## changes colors by an exclusive or
    keepCommand ## remember how a part looks
    putBackCommand ## show that again, there or elsewhere
    showCommand ## copy the whole page to the screen
    paletteCommand ## the colors from now on
    pointerCommand ## the pointer and what is around it
    pointerShapeCommand ## what the pointer looks like from now on
  DrawCommand* = object
    canvas*: Canvas ## where it is done
    color*: uint8 ## a place in the palette
    case kind*: DrawCommandKind
    of fillCommand, shadeCommand:
      box*: Area
    of lineCommand:
      x*, y*, toX*, toY*: int ## both ends are drawn
      pattern*: uint16 ## sixteen pixels of the line; those of a 0 are left out
    of textCommand:
      textX*, textY*: int
      text*: string ## in the game's own letters, as its fonts have them
      size*: TextSize
      leastRoom*: int ## no letter takes less
    of keepCommand, putBackCommand:
      part*: Area
      memory*: Address ## where the original keeps it, which tells such parts apart
    of pictureCommand, pointerCommand:
      picture*: PixelPicture
      isPhoto*: bool ## and not what was drawn before anybody followed
    of showCommand: discard
    of paletteCommand:
      palette*: Palette
    of pointerShapeCommand:
      shape*: string ## `pointerSize` rows of places in the palette; 0 lets the picture through
  Report* = proc (command: sink DrawCommand) {.gcsafe.}
  DrawingReporter* = ref object
    ## Follows what the original draws.
    report: Report
    kept: Table[Address, PixelPicture] ## what the original remembers, by where it does
    levels: PaletteLevels ## those last reported
    shape: string ## the same for the pointer
    screen: ref Picture

const
  pointerSize* = 11 ## pixels, across and down

  fillBox = 0x18C7C'u32
  drawLine = 0xBD728'u32
  drawText = 0x1A68C'u32
  keepPage = 0x1B0F4'u32
  keepScreen = 0x1B1FC'u32
  putOnPage = 0x1B180'u32
  putOnScreen = 0x1B28C'u32

  blockHead = 6 ## a block of pixels starts with its width, height and depth
  pageBlock = 0xA476FC'u32.listed ## the page itself, a block like any other
  pointerBlock = 0xADFEE5'u32.listed
  pointerShapesAt = [0xF41EC'u32.listed, 0xF42DE'u32.listed] ## two bytes for each pixel
  pointerChoiceAt = 0xF43D0'u32.listed
  levelsAt = 0xA44C90'u32.listed ## the colors that the page is meant for
  colorAt = 0xADFE5C'u32.listed
  penX = 0xADFE62'u32.listed
  penY = 0xADFE64'u32.listed
  leastRoomAt = 0xADFE52'u32.listed
  fillModeAt = 0xF41E2'u32.listed
  fontAt = 0xF41E4'u32.listed
  patternAt = 0xF6C48'u32.listed ## the first pixel is the lowest bit
  filledBox = 3 ## 2 is an outline, which is made of lines
  shading = 4'u16
  poundInDos = '\x9C'
  poundInWindows = '\xA3'

func signedHalf(computer: Computer; register: Register): int =
  ## The lower half of a register as a signed number.
  int(cast[int16](computer.processor[register] and 0xFFFF))

func argument(computer: Computer; number: int): int =
  ## A signed argument on the stack; the first is number 1.
  int(computer.memory.read(computer.processor[esp] + uint32(4 * number), int16))

func areaUpTo(x, y, lastX, lastY: int): Area = area(x, y, lastX - x + 1, lastY - y + 1)

proc reportBox(reporter: DrawingReporter; computer: Computer) =
  ## A filled or shaded box.
  if computer.signedHalf(eax) != filledBox: return
  let isShade = computer.memory.read(fillModeAt, uint16) == shading
  let box = areaUpTo(computer.signedHalf(edx), computer.signedHalf(ebx), computer.signedHalf(ecx),
                     computer.argument(1))
  let color = computer.memory.read(colorAt, uint8)
  reporter.report if isShade: DrawCommand(kind: shadeCommand, color: color, box: box)
                  else: DrawCommand(kind: fillCommand, color: color, box: box)

proc reportLine(reporter: DrawingReporter; computer: Computer) =
  reporter.report DrawCommand(kind: lineCommand, x: computer.argument(2), y: computer.argument(3),
                              toX: computer.argument(4), toY: computer.argument(5),
                              color: uint8(computer.argument(6) and 0xFF),
                              pattern: computer.memory.read(patternAt, uint16))

proc reportText(reporter: DrawingReporter; computer: Computer) =
  template memory: untyped = computer.memory
  let text = memory.readText(computer.processor[eax]).replace(poundInDos, poundInWindows)
  reporter.report DrawCommand(kind: textCommand, text: text,
                              textX: memory.read(penX, int16), textY: memory.read(penY, int16),
                              size: TextSize(memory.read(fontAt, uint16) + 1),
                              color: memory.read(colorAt, uint8),
                              leastRoom: memory.read(leastRoomAt, int16))

proc readScreen(reporter: DrawingReporter; computer: Computer) =
  ## Look at the screen as it is now.
  computer.card.copyPicture(computer.memory, reporter.screen[])

func readPart(reporter: DrawingReporter; computer: Computer; canvas: Canvas;
              part: Area): PixelPicture =
  ## The pixels of a part of the page, or of the screen as it was last looked at.
  result = PixelPicture(area: part, pixels: newString(part.width * part.height))
  if result.pixels.len == 0: return
  for row in 0 ..< part.height:
    let start = (part.y + row) * pictureWidth + part.x
    let source = case canvas
      of hiddenPage: computer.memory.place(pageBlock + uint32(blockHead + start), part.width)
      of shownScreen: addr reporter.screen[start]
    copyMem(addr result.pixels[row * part.width], source, part.width)

proc reportKeeping(reporter: DrawingReporter; computer: Computer; canvas: Canvas) =
  ## A part of the page or the screen is kept in a block of the original's memory.
  let part = areaUpTo(computer.signedHalf(eax), computer.signedHalf(edx),
                      computer.signedHalf(ebx), computer.signedHalf(ecx))
  let memory = computer.memory.read(computer.processor[esp] + 4, Address)
  if canvas == shownScreen: reporter.readScreen(computer)
  reporter.kept[memory] = reporter.readPart(computer, canvas, part)
  reporter.report DrawCommand(kind: keepCommand, canvas: canvas, part: part, memory: memory)

proc reportPalette(reporter: DrawingReporter; computer: Computer) =
  ## Tell the colors if they are not the ones told last.
  var levels: PaletteLevels
  copyMem(addr levels, computer.memory.place(levelsAt, sizeof(levels)), sizeof(levels))
  if levels == reporter.levels: return
  reporter.levels = levels
  reporter.report DrawCommand(kind: paletteCommand, palette: levels.toPalette)

proc reportPointerShape(reporter: DrawingReporter; computer: Computer) =
  ## Tell what the pointer alone looks like, if that has changed.
  let choice = computer.memory.read(pointerChoiceAt, uint8)
  var shape = newString(pointerSize * pointerSize)
  for i, pixel in shape.mpairs:
    pixel = char(computer.memory.read(pointerShapesAt[ord(choice != 0)] + uint32(2 * i), uint8))
  if shape == reporter.shape: return
  reporter.shape = shape
  reporter.report DrawCommand(kind: pointerShapeCommand, shape: shape)

func isKept(reporter: DrawingReporter; memory: Address; picture: PixelPicture): bool =
  ## Does this block still hold what was once kept in it?
  if memory notin reporter.kept: return false
  let kept = reporter.kept[memory]
  kept.area.width == picture.area.width and kept.area.height == picture.area.height and
    kept.pixels == picture.pixels

proc reportPutting(reporter: DrawingReporter; computer: Computer; canvas: Canvas) =
  ## A block of pixels is put on the page or the screen.
  reporter.reportPalette(computer)
  let start = computer.processor[ebx]
  if start == pageBlock:
    reporter.report DrawCommand(kind: showCommand, canvas: shownScreen)
    return
  let part = area(computer.signedHalf(eax), computer.signedHalf(edx),
                  int(computer.memory.read(start, uint16)),
                  int(computer.memory.read(start + 2, uint16)))
  let pixels = computer.memory.readBytes(start + blockHead, part.width * part.height)
  let picture = PixelPicture(area: part, pixels: pixels)
  if start == pointerBlock:
    reporter.reportPointerShape(computer)
    reporter.report DrawCommand(kind: pointerCommand, canvas: canvas, picture: picture)
  elif reporter.isKept(start, picture):
    reporter.report DrawCommand(kind: putBackCommand, canvas: canvas, part: part, memory: start)
  else:
    reporter.report DrawCommand(kind: pictureCommand, canvas: canvas, picture: picture,
                                isPhoto: canvas == hiddenPage)

proc reportEverything*(reporter: DrawingReporter; computer: Computer) =
  ## Tell what is on the page and on the screen now, for whoever starts to follow in the middle.
  const whole = area(0, 0, pictureWidth, pictureHeight)
  reporter.readScreen(computer)
  reporter.reportPalette(computer)
  reporter.reportPointerShape(computer)
  for canvas in Canvas:
    reporter.report DrawCommand(kind: pictureCommand, canvas: canvas,
                                picture: reporter.readPart(computer, canvas, whole))

proc followDrawing*(computer: Computer; report: Report): DrawingReporter {.discardable.} =
  ## Call `report` with each command from now on, before the original carries it out itself.
  let reporter = DrawingReporter(report: report, screen: new Picture)
  computer.onReaching(fillBox, proc (computer: Computer) = reporter.reportBox(computer))
  computer.onReaching(drawLine, proc (computer: Computer) = reporter.reportLine(computer))
  computer.onReaching(drawText, proc (computer: Computer) = reporter.reportText(computer))
  proc follow(keep, put: Address; canvas: Canvas) =
    computer.onReaching(keep, proc (computer: Computer) = reporter.reportKeeping(computer, canvas))
    computer.onReaching(put, proc (computer: Computer) = reporter.reportPutting(computer, canvas))
  follow(keepPage, putOnPage, hiddenPage)
  follow(keepScreen, putOnScreen, shownScreen)
  reporter
