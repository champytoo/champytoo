## Pictures in 256 colors, as the game has them.

import areas

const
  pictureWidth* = 640 ## of a whole page
  pictureHeight* = 480

type
  Color* = object
    red*, green*, blue*: uint8
  Palette* = array[256, Color]
  Picture* = array[pictureWidth * pictureHeight, uint8] ## the palette index of each pixel
  PixelPicture* = object
    ## A picture of any size whose pixels are places in the palette.
    area*: Area ## where it goes
    pixels*: string

const wholePage* = area(0, 0, pictureWidth, pictureHeight)
