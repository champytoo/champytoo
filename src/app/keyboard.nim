## Which keys reach the game, and as what: with the numbers that the original has for them.
##
## `*` ended the original at once, and still does the same as closing the window. While somebody
## types it is a letter like others. `&` wrote a picture of the screen to the original's folder, and
## means nothing special now.

import std/options
import ../ui/display

type SpecialKey* = enum
  ## A key that is not a character, with the BIOS code that the original knows it by. The
  ## original has no `backKey`: with that, B on a controller and Delete go back by one step.
  backKey = 0x001B, escapeKey = 0x011B, backspaceKey = 0x0E08, enterKey = 0x1C0D

const
  typeable = {' ' .. '~'}
  leaveKey = uint16('*')

func toKeyCode*(character: char): Option[uint16] =
  ## The code of a typed character, or none for one that the original cannot take.
  if character in typeable: some(uint16(character)) else: none(uint16)

func toTypedKey*(code: uint16): Option[TypedKey] =
  ## What a key means for a text, if anything.
  if code == uint16(enterKey): some(TypedKey(kind: accepts))
  elif code in [uint16(escapeKey), uint16(backKey)]: some(TypedKey(kind: givesUp))
  elif code == uint16(backspaceKey): some(TypedKey(kind: takesLetter))
  elif code in uint16(' ') .. uint16('~'): some(TypedKey(kind: addsLetter, letter: $char(code)))
  else: none(TypedKey)

func isLeaving*(code: uint16; isTyping: bool): bool = code == leaveKey and not isTyping
  ## Does a key end the program?
