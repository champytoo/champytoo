## Find where pictures differ.

import std/[options, sequtils]
import ui/[controls, draw_commands, pictures]

const
  pictureSize* = pictureWidth * pictureHeight
  mostLeft = 63 ## pixels of one photo that the original begins the next one with

func findShift*(photo, clean: openArray[uint8]): Option[int] =
  ## By how many pixels a photo is moved to the right, if it is the same but for that.
  for shift in 0 .. mostLeft:
    if equalMem(addr photo[shift], addr clean[0], pictureSize - shift): return some(shift)
  none(int)

func findOutline*(screen, page: Picture; pointer: MouseState): seq[(int, int)] =
  ## Where the screen has what is not on the page, but for the pointer.
  result = @[]
  for i, color in screen:
    let (x, y) = (i mod pictureWidth, i div pictureWidth)
    let isPointer = x in pointer.x ..< pointer.x + pointerSize and
      y in pointer.y ..< pointer.y + pointerSize
    if color != page[i] and not isPointer: result.add (x, y)

func corners*(places: seq[(int, int)]): array[4, int] =
  ## The left, top, right and bottom end of these places.
  let (xs, ys) = (places.mapIt(it[0]), places.mapIt(it[1]))
  [xs.min, ys.min, xs.max, ys.max]
