## Pictures in the PCX format, with one byte for each pixel and 256 colors.

import bytes

type PcxPicture* = object
  width*, height*: int
  pixels*: string ## places in the palette
  colors*: string ## red, green and blue of each place

const
  edgesAt = 4 ## left, top, right and bottom
  planesAt = 65
  rowSizeAt = 66
  headerSize = 128
  colorsSize = 256 * 3
  repeatMark = 0xC0'u8 ## from here on a byte says how often the next one comes
  mostRepeats = 0x3F'u8

func unpack(data: string; size: int): string =
  ## The first `size` bytes of the picture.
  result = newStringOfCap(size)
  var at = headerSize
  while result.len < size:
    let first = data.read(at, uint8)
    inc at
    if first < repeatMark: result.add char(first)
    else:
      for _ in 1'u8 .. (first and mostRepeats): result.add data[at]
      inc at

func readPcx*(data: string): PcxPicture =
  ## The picture in the contents of a file. Raises if it is of another kind.
  func edge(number: int): int = int(data.read(edgesAt + 2 * number, uint16))
  (result.width, result.height) = (edge(2) - edge(0) + 1, edge(3) - edge(1) + 1)
  if data.read(planesAt, uint8) != 1 or int(data.read(rowSizeAt, uint16)) != result.width:
    raise newException(ValueError, "a picture without 256 colors")
  result.pixels = data.unpack(result.width * result.height)
  result.pixels.setLen(result.width * result.height)
  result.colors = data[^colorsSize .. ^1]
