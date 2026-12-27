## Choosing letters one after another, for typing without a keyboard.

import std/[math, strutils]

const alphabet = "abcdefghijklmnopqrstuvwxyz '-.0123456789"

func nextLetter*(letter: char; step: int; capital: bool): char =
  ## The letter `step` places after this one, and around at the end.
  let next = alphabet[euclMod(alphabet.find(letter.toLowerAscii) + step, alphabet.len)]
  if capital: next.toUpperAscii else: next

func firstLetter*(step: int; capital: bool): char =
  ## The letter to begin with when going forwards, or backwards with a negative `step`.
  let letter = if step > 0: alphabet[0] else: alphabet[^1]
  if capital: letter.toUpperAscii else: letter
