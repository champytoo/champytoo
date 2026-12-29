## The texts in the files of the original, one byte for each letter, as UTF-8 and back.

import std/unicode
from std/strutils import allCharsInSet

type SpecialByte = range['\x80' .. '\x9F']

const
  specialBytes: set[char] = {SpecialByte.low .. SpecialByte.high}
  specialLetters: array[SpecialByte, int] = [
    0x20AC, 0x81, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160, 0x2039,
    0x0152, 0x8D, 0x017D, 0x8F, 0x90, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x9D, 0x017E, 0x0178]
    ## What these bytes stand for in Windows. All others are the first letters of Unicode.

func toRune(letter: char): Rune =
  Rune(if letter in specialBytes: specialLetters[letter] else: ord(letter))

func decode*(text: string): string =
  ## A text of the original as UTF-8.
  if text.allCharsInSet({'\0' .. '\x7F'}): return text
  result = ""
  for letter in text: result.add letter.toRune

func isInOriginal(letter: Rune): bool =
  ## Do the original's files have a byte for a letter?
  (int(letter) <= 0xFF and char(letter) notin specialBytes) or int(letter) in specialLetters

func canEncode*(text: string): bool =
  ## Do the original's files have all letters of a text?
  for letter in text.runes:
    if not letter.isInOriginal: return false
  true

func encode*(text: string): string =
  ## A UTF-8 text as the original's files have it. Raises if they have no such letter.
  result = ""
  for letter in text.runes:
    if not letter.isInOriginal:
      raise newException(ValueError, "the files of the game have no letters for " & text)
    let place = specialLetters.find(int(letter))
    result.add(if place < 0: char(letter) else: char(ord(SpecialByte.low) + place))

func readable*(text: string): string =
  ## A text from elsewhere, such as the name of a folder, without what cannot be written alone. An
  ## accent that is a character of its own is left out.
  const accents = 0x300 .. 0x36F
  result = ""
  for letter in text.runes:
    if int(letter) in accents: continue
    result.add(if int(letter) < ord(' '): "?" else: $letter)
