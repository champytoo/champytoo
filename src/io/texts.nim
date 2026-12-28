## The game's texts, one byte for each character, as UTF-8 and back.
##
## The bytes are taken as the first 256 characters of Unicode.

import std/unicode

func decode*(text: string): string =
  ## A text of the game as UTF-8.
  result = ""
  for character in text: result.add Rune(character)

func readable*(text: string): string =
  ## A text from elsewhere, such as the name of a folder, with nothing in it that the game has no
  ## letters for. An accent that is a character of its own is left out.
  const accents = 0x300 .. 0x36F
  result = ""
  for rune in text.runes:
    if int(rune) in accents: continue
    result.add(if int(rune) in 32 .. 255: $rune else: "?")

func encode*(text: string): string =
  ## A UTF-8 text as the game stores it. Raises if the game has no such character.
  result = ""
  for rune in text.runes:
    if int(rune) > 255: raise newException(ValueError, "the game has no letters for " & text)
    result.add char(rune)
