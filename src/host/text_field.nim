## The keys that the player types a text with.

import std/options
import ../io/texts
import ../ui/display
import computer, guest_memory, layout, processor

type Typing* = object
  isTyping*: bool
  lastLetter*: Option[char] ## none if there is no letter yet, or one that no key has

const
  takeKey = 0x139E8'u32 ## 0 if there is none
  finishPage = 0x14EE0'u32 ## shows it, if it was not yet
  hidePointer = 0x13570'u32
  showPointer = 0x13714'u32
  pointerShownAt = [0xADFE58'u32.listed, 0xADFE5A'u32.listed]
  pointerAt = [0xADFE5E'u32.listed, 0xADFE60'u32.listed]
  pressedButton = 0xF41E6'u32.listed
  pressedLast = 0xA4497C'u32.listed
  gaveUpTyping = 0xA44980'u32.listed ## with the Escape key
  (backspace, enter, escape, delete) = ('\b', '\r', '\e', '\x7F')

proc readTyping*(computer: Computer): Typing =
  ## Is the player typing, and what was the last letter?
  if computer.typed.isNone: return
  let text = computer.typed.get
  result.isTyping = true
  if text != "" and text[^1] <= '~': result.lastLetter = some(text[^1])

proc followMouse(computer: Computer) =
  ## Move the pointer to where the mouse is now, and remember its button.
  let memory = computer.memory
  for i, place in pointerAt:
    if memory.read(place, int16) != memory.read(pointerShownAt[i], int16):
      computer.call(hidePointer, noRegisters)
      computer.call(showPointer, noRegisters)
      break
  let button = memory.read(pressedButton, uint16)
  if button != 0: memory.write(pressedLast, uint8(button))

proc askForKey*(computer: Computer; typed: string): TypedKey =
  ## Wait for a key that has a meaning for a text, of which so much is `typed`.
  computer.call(finishPage, noRegisters)
  computer.typed = some(typed)
  defer: computer.typed = none(string)
  while true:
    let key = char(computer.call(takeKey, {eax: 0}) and 0xFF)
    computer.followMouse
    case key
    of backspace, delete: return TypedKey(kind: takesLetter)
    of enter: return TypedKey(kind: accepts)
    of escape:
      computer.memory.write(gaveUpTyping, 1'u8)
      return TypedKey(kind: givesUp)
    elif key >= ' ': return TypedKey(kind: addsLetter, letter: ($key).decode)
