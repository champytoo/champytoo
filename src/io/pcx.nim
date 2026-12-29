## Pictures in the PCX format, with one byte for each pixel and 256 colors.

import bytes

type PcxPicture = object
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

func unpack(cursor: var Cursor; size: int): string =
  ## The first `size` bytes of the picture.
  result = ""
  while result.len < size:
    let first = cursor.takeNumber(uint8)
    if first < repeatMark: result.add char(first)
    else:
      let repeated = char(cursor.takeNumber(uint8))
      for _ in 1'u8 .. (first and mostRepeats): result.add repeated
  result.setLen(size)

func readPcx*(data: string): PcxPicture =
  ## The picture in the contents of a file. Raises a `StoredError` if it is damaged, or of another
  ## kind.
  if data.len < headerSize: raise newException(StoredError, "no picture")
  func edge(number: int): int = int(data.read(edgesAt + 2 * number, uint16))
  (result.width, result.height) = (edge(2) - edge(0) + 1, edge(3) - edge(1) + 1)
  if result.width < 1 or result.height < 1:
    raise newException(StoredError, "a picture without a size")
  if data.read(planesAt, uint8) != 1 or int(data.read(rowSizeAt, uint16)) != result.width:
    raise newException(StoredError, "a picture without 256 colors")
  var cursor = Cursor(data: data, at: headerSize)
  result.pixels = cursor.unpack(result.width * result.height)
  if cursor.left < colorsSize: raise newException(StoredError, "a picture without its colors")
  result.colors = data[^colorsSize .. ^1]
