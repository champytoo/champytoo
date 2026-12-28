## How far apart clubs are.

import std/[math, options]
import clubs

const mapScale = (975.0, 0.01) ## in this order, for the original's rounding

func wrapByte*(number: int): int = floorMod(number + 128, 256) - 128
  ## The original keeps some numbers in 8 bits, and others come out if they do not fit.

func wrapShort*(number: int): int = floorMod(number + 0x8000, 0x10000) - 0x8000
  ## The same for 16 bits: whoever would have the most gets less than nothing.

func findDistance*(one, other: Club): Option[int] =
  ## The distance between two clubs, if the map has both.
  if one.x == 0 or other.x == 0: return none(int)
  let (across, along) = (wrapByte(one.x - other.x), wrapByte(one.y - other.y))
  let (scale, unit) = mapScale
  some(int(sqrt(float(across * across + along * along)) * scale * unit))
