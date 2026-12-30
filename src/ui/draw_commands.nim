## Everything that can be painted, told as commands instead of pixels, so that a painter can carry
## them out at any resolution.
##
## A page is drawn on a hidden canvas first, and copied to the screen when it is finished.

import areas, lettering, pictures

type
  Canvas* = enum
    ## What can be drawn on.
    hiddenPage, shownScreen
  DrawCommandKind* = enum
    fillCommand, lineCommand, textCommand, pictureCommand
    shadeCommand ## changes colors by an exclusive or
    keepCommand ## remember how a part looks
    putBackCommand ## show that again, there or elsewhere
    showCommand ## copy the whole page to the screen
    paletteCommand ## the colors from now on
    pointerCommand ## the pointer and what is around it
    pointerShapeCommand ## what the pointer looks like from now on
    fadeCommand ## the screen goes dark before what follows, and then comes back
  PointerLook* = enum
    arrow, football ## while the game waits for the player, and while it computes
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
      text*: string
      size*: TextSize
      leastRoom*: int ## no letter takes less
    of keepCommand, putBackCommand:
      part*: Area
      place*: int ## where it is kept, which tells such parts apart
    of pictureCommand, pointerCommand:
      picture*: PixelPicture
      isPhoto*: bool ## and not what was drawn before anybody followed
    of showCommand, fadeCommand: discard
    of paletteCommand:
      palette*: ref Palette ## Nobody changes it. There are too many commands for each to have one.
    of pointerShapeCommand:
      shapes*: array[PointerLook, string]
        ## `pointerSize` rows of places in the palette each; 0 lets the picture through
  Report* = proc (command: sink DrawCommand) {.gcsafe.}

const
  pointerSize* = 11 ## pixels, across and down
  wholeLine* = 0xFFFF'u16 ## the pattern of a line without gaps
  shadeStep* = 64'u8 ## between each color of a photo and the same one in a shade

func toCommand*(palette: Palette): DrawCommand =
  ## Have these colors from now on.
  result = DrawCommand(kind: paletteCommand, palette: new Palette)
  result.palette[] = palette
