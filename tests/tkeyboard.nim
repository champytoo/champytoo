## What the keys mean.
##
## Needs nothing of the original.

import std/options
import app/keyboard
import ui/display
import suites

suite "the keyboard":
  test "ends the program with the star, but not while somebody types":
    let star = '*'.toKeyCode.get
    check star.isLeaving(isTyping = false)
    check not star.isLeaving(isTyping = true)
    check star.toTypedKey.get.letter == "*"
    check not 'a'.toKeyCode.get.isLeaving(isTyping = false)

  test "types all letters that there are":
    for letter in ' ' .. '~': check letter.toKeyCode == some(uint16(letter))
    check '\n'.toKeyCode.isNone
