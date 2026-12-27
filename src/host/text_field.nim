## Is the player typing, and what was the last letter?
##
## One routine of the original takes all typed text. It asks for keys in a loop of its own.

import std/options
import computer, guest_memory, processor

type Typing* = object
  isTyping*: bool
  lastLetter*: Option[char] ## none if there is no letter yet

const
  asksForKey = 0x14AA7'u32
  sizeAt = 0x50'u32 ## from `esp`; the text is at `esp` itself

proc readTyping(computer: Computer): Typing =
  let text = computer.processor[esp]
  let size = computer.memory.read(text + sizeAt, uint8)
  result.isTyping = true
  if size > 0: result.lastLetter = some(char(computer.memory.read(text + size - 1, uint8)))

proc onTyping*(computer: Computer; action: proc (typing: Typing) {.gcsafe.}) =
  ## Do `action` whenever the next request for input will come from the text field.
  computer.onReaching(asksForKey, proc (computer: Computer) = action(computer.readTyping))
