## Which keys reach the game, and as what: with the numbers that the original has for them.
##
## `*` ended the original at once without saving, and `&` wrote a picture of the screen to its folder.
## Neither is sent.

import std/options

type SpecialKey* = enum
  ## A key that is not a character, with the BIOS code that the original knows it by.
  escapeKey = 0x011B, backspaceKey = 0x0E08, enterKey = 0x1C0D

const typeable = {' ' .. '~'} - {'*', '&'}

func toKeyCode*(character: char): Option[uint16] =
  ## The code of a typed character, or none for one that the original cannot take.
  if character in typeable: some(uint16(character)) else: none(uint16)
