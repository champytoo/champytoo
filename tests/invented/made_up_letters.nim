## The fonts of the invented game. Their letters are made of strokes, like those of a clock.

import std/[strutils, tables]
import io/bytes

type
  Stroke = enum
    ## Lines between the corners and the middle of a letter, clockwise from the top.
    top = 'a', upperRight = 'b', lowerRight = 'c', bottom = 'd', lowerLeft = 'e', upperLeft = 'f'
    middle = 'g', upperMast = 'h', lowerMast = 'i', risingUp = 'j', fallingUp = 'k'
    risingDown = 'l', fallingDown = 'm'

const
  letterStrokes = {
    'A': "abcefg", 'B': "abcdhig", 'C': "adef", 'D': "abcdhi", 'E': "adefg", 'F': "aefg",
    'G': "acdefg", 'H': "bcefg", 'I': "adhi", 'J': "bcde", 'K': "efjm", 'L': "def",
    'M': "bcefjk", 'N': "bcefkm", 'O': "abcdef", 'P': "abefg", 'Q': "abcdefm", 'R': "abefgm",
    'S': "acdfg", 'T': "ahi", 'U': "bcdef", 'V': "efjl", 'W': "bceflm", 'X': "jklm",
    'Y': "jki", 'Z': "adjl", '0': "abcdef", '1': "bc", '2': "abdeg", '3': "abcdg", '4': "bcfg",
    '5': "acdfg", '6': "acdefg", '7': "abc", '8': "abcdefg", '9': "abcdfg", '-': "g", '+': "ghi",
    '/': "jl", '*': "ghijklm", '\'': "h", '"': "bh", '(': "jm", ')': "kl", '<': "jm",
    '>': "kl", '?': "abgi", '!': "h", '%': "jlfc", '&': "adefgm", '=': "dg", '_': "d",
    ',': "l", '.': "", ':': "", ';': "l", '#': "bcefgd"}.toTable
  firstCode = 32
  lastCode = 255
  (heightAt, firstCodeAt, lastCodeAt, widthsAt) = (0x58, 0x5F, 0x60, 0x76)
  columnWidth = 8
  narrow = {' ', '.', ',', ':', ';', '!', '\''}

type Shape = object
  ## Where the strokes of a letter are.
  left, center, right, top, middle, bottom: int

func ends(shape: Shape; stroke: Stroke): array[4, int] =
  ## Where a stroke begins and ends, across and down.
  case stroke
  of top: [shape.left, shape.top, shape.right, shape.top]
  of upperRight: [shape.right, shape.top, shape.right, shape.middle]
  of lowerRight: [shape.right, shape.middle, shape.right, shape.bottom]
  of bottom: [shape.left, shape.bottom, shape.right, shape.bottom]
  of lowerLeft: [shape.left, shape.middle, shape.left, shape.bottom]
  of upperLeft: [shape.left, shape.top, shape.left, shape.middle]
  of middle: [shape.left, shape.middle, shape.right, shape.middle]
  of upperMast: [shape.center, shape.top, shape.center, shape.middle]
  of lowerMast: [shape.center, shape.middle, shape.center, shape.bottom]
  of risingUp: [shape.center, shape.middle, shape.right, shape.top]
  of fallingUp: [shape.left, shape.top, shape.center, shape.middle]
  of risingDown: [shape.left, shape.bottom, shape.center, shape.middle]
  of fallingDown: [shape.center, shape.middle, shape.right, shape.bottom]

func pixelsOf(letter: char; width, rise, capital: int): seq[(int, int)] =
  ## The points of a letter. Small ones are lower than capitals, and have the same strokes.
  let start = if letter in LowercaseLetters: rise + capital div 4 else: rise
  let shape = Shape(right: width - 2, center: (width - 2) div 2, top: start,
                    middle: (start + rise + capital - 1) div 2, bottom: rise + capital - 1)
  result = if letter in {'.', ':', '!', ';'}: @[(0, shape.bottom)] else: @[]
  if letter in {':', ';'}: result.add (0, shape.middle)
  for mark in letterStrokes.getOrDefault(letter.toUpperAscii, if letter > '~': "abcdef" else: ""):
    let ends = shape.ends(Stroke(mark))
    let steps = max(abs(ends[2] - ends[0]), abs(ends[3] - ends[1]))
    for step in 0 .. steps:
      let part = max(steps, 1)
      result.add (ends[0] + (ends[2] - ends[0]) * step div part,
                  ends[1] + (ends[3] - ends[1]) * step div part)

func toColumns(pixels: seq[(int, int)]; width, height: int): string =
  ## A letter as the file has it: columns of eight pixels, a byte for each row of them.
  result = '\0'.repeat((width + columnWidth - 1) div columnWidth * height)
  for (x, y) in pixels:
    let at = x div columnWidth * height + y
    result[at] = char(ord(result[at]) or 0x80 shr (x mod columnWidth))

func makeFont*(rise, capital: int): string =
  ## A `.FNT` file whose capitals are so high, with so much room above them.
  let height = rise + capital + rise
  result = '\0'.repeat(widthsAt + (lastCode - firstCode + 1) * 4)
  result.write heightAt, uint16(height)
  result.write firstCodeAt, uint8(firstCode)
  result.write lastCodeAt, uint8(lastCode)
  for code in firstCode .. lastCode:
    let letter = char(code)
    let width = if letter in narrow: capital div 3 + 1 else: capital * 2 div 3 + 1
    let entry = widthsAt + 4 * (code - firstCode)
    result.write entry, uint16(width)
    result.write entry + 2, uint16(result.len)
    result.add letter.pixelsOf(width, rise, capital).toColumns(width, height)
