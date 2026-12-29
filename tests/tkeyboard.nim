## What the keys mean.
##
## Needs nothing of the original.

import std/[options, unicode]
import app/player_input
import ui/display
import suites

suite "the keyboard":
  test "ends the program with the star, but not while somebody types":
    let star = '*'.code
    check star.isLeaving(isTyping = false)
    check not star.isLeaving(isTyping = true)
    check star.toTypedKey.get.letter == "*"
    check not 'a'.code.isLeaving(isTyping = false)

  test "types the letters of all languages":
    for letter in "a~Öðłşяά".runes:
      check letter.isTypeable
      check letter.code.toTypedKey.get.letter == $letter
    for sign in ["\n", "\x7F", "\u0085"]: check not sign.runeAt(0).isTypeable

  test "has a character only for letters that a page may ask for":
    check 'c'.code.character == 'c'
    for key in [escapeKey.code, "ö".runeAt(0).code]: check key.character == noCharacter
