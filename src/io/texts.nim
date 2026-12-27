## The game's texts, one byte for each character, as UTF-8 and back.
##
## The bytes are taken as the first 256 characters of Unicode.

import std/unicode

func decode*(text: string): string =
  ## A text of the game as UTF-8.
  for character in text: result.add Rune(character)

func encode*(text: string): string =
  ## A UTF-8 text as the game stores it. Raises if the game has no such character.
  for rune in text.runes:
    if int(rune) > 255: raise newException(ValueError, "the game has no letters for " & text)
    result.add char(rune)
