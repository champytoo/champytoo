## Everything that can be painted, told as commands instead of pixels, so that a painter can carry
## them out at any resolution.
##
## A page is drawn on a hidden canvas first, and copied to the screen when it is finished.

import ../io/fonts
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
    fontsCommand ## what texts are written in from now on
    fadeCommand ## the screen goes dark before what follows, and then comes back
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
      place*: int ## where it is kept, which tells such parts apart
    of pictureCommand, pointerCommand:
      picture*: PixelPicture
      isPhoto*: bool ## and not what was drawn before anybody followed
    of showCommand, fadeCommand: discard
    of paletteCommand:
      palette*: Palette
    of pointerShapeCommand:
      shape*: string ## `pointerSize` rows of places in the palette; 0 lets the picture through
    of fontsCommand:
      fonts*: seq[Font] ## one for each size of texts, from the smallest
  Report* = proc (command: sink DrawCommand) {.gcsafe.}

const
  pointerSize* = 11 ## pixels, across and down
  wholeLine* = 0xFFFF'u16 ## the pattern of a line without gaps
  shadeStep* = 64'u8 ## between each color of a photo and the same one in a shade

func font*(command: DrawCommand; size: TextSize): lent Font =
  ## The one for a size, of a command that brings all of them.
  command.fonts[ord(size) - ord(TextSize.low)]
