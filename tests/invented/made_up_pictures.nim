## The pictures of the invented game: plain slopes of color, and a pitch with its lines.

import std/strutils
import io/bytes

const
  (width, height) = (640, 480) ## of a page
  headerSize = 128
  start = "\x0A\5\1\x08" ## of every such file with 256 colors
  colorsFollow = '\x0C'
  (edgesAt, planesAt, rowSizeAt) = (4, 65, 66)
  mostRepeats = 0x3F
  repeatMark = 0xC0
  shades = 32

func pack(row: string): string =
  ## Say of equal pixels only how many there are.
  result = ""
  var at = 0
  while at < row.len:
    var count = 1
    while at + count < row.len and count < mostRepeats and row[at + count] == row[at]: inc count
    result.add char(repeatMark + count) & row[at]
    at += count

func makePhoto*(red, green, blue: int): string =
  ## A `.PCX` file that is darkest at the top.
  result = start & '\0'.repeat(headerSize - start.len)
  for (edge, value) in [(2, width - 1), (3, height - 1)]:
    result.write edgesAt + 2 * edge, uint16(value)
  result.write planesAt, 1'u8
  result.write rowSizeAt, uint16(width)
  for y in 0 ..< height: result.add char(y * shades div height).repeat(width).pack
  result.add colorsFollow
  for shade in 0 .. 255:
    for part in [red, green, blue]: result.add char(part * min(shade, shades) div shades)

func makePitch*(): string =
  ## `PITCH.GFX`, which goes behind the tactics.
  const (across, down, border, green, white) = (400, 300, 10, '\x95', '\x81')
  result = '\0'.repeat(6)
  result.write 0, uint16(across)
  result.write 2, uint16(down)
  result.write 4, 8'u16
  for y in 0 ..< down:
    for x in 0 ..< across:
      let isLine = x in [border, across - border] or y in [border, down div 2, down - border]
      result.add(if isLine: white else: green)
