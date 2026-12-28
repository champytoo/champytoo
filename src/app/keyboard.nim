## Which keys reach the game, and as what.
##
## `*` ended the original at once, and still does the same as closing the window. While somebody
## types it is a letter like others. `&` wrote a picture of the screen to the original's folder, and
## means nothing special now.

import std/[options, unicode]
import ../ui/display

type
  SpecialKey* = enum
    ## A key that is not a letter.
    backKey ## goes back by one step; the original does not have it
    escapeKey, backspaceKey, enterKey
  KeyCode* = distinct int32 ## a letter by its number in Unicode, or a special key below 0

const
  ascii = ord(' ') .. ord('~')
  otherLetters = 0xA0 .. int(int32.high) ## what is between has signs for machines
  noCharacter* = '\0' ## for a key that has none of ASCII

func `==`*(one, other: KeyCode): bool {.borrow.}

func `$`*(code: KeyCode): string = $int(code)

func code*(key: SpecialKey): KeyCode = KeyCode(-1 - ord(key))

func code*(letter: Rune): KeyCode = KeyCode(int32(letter))

func code*(letter: char): KeyCode = KeyCode(ord(letter))

func isTypeable*(letter: Rune): bool = int(letter) in ascii or int(letter) in otherLetters
  ## Is it something to write?

func character*(code: KeyCode): char =
  ## The character of a key, for those who only ask for a few of them.
  if int(code) in ascii: char(code) else: noCharacter

func toTypedKey*(code: KeyCode): Option[TypedKey] =
  ## What a key means for a text, if anything.
  if code == enterKey.code: some(TypedKey(kind: accepts))
  elif code in [escapeKey.code, backKey.code]: some(TypedKey(kind: givesUp))
  elif code == backspaceKey.code: some(TypedKey(kind: takesLetter))
  elif Rune(code).isTypeable: some(TypedKey(kind: addsLetter, letter: $Rune(code)))
  else: none(TypedKey)

func isLeaving*(code: KeyCode; isTyping: bool): bool = code == '*'.code and not isTyping
  ## Does a key end the program?
