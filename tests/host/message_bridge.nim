## The pages with a message or a question, in the place of the original's.

import io/records
import original_saves/original_memory
import ui/[display, letters, page]
import computer, messages, processor, stand_ins

const
  messageAt* = 0x154A4'u32 ## heading, title, text, and which answers there are
  lineAt* = 0x156F4'u32 ## the same with the text as a single line

proc show(computer: Computer; display: Display; registers: Registers; isLine: bool): int =
  ## Show what a routine of the original has to say. With a negative number of answers, the routine
  ## waits for the player by itself.
  let number = int(cast[int8](registers[ecx] and 0xFF))
  let letter = computer.memory.readLetter(registers[eax], registers[edx], registers[ebx], isLine,
                                          abs(number).meaning(Answers))
  if number >= 0: return display.open(Photo(), letter)
  display.show(display.lettering.messagePage(Photo(), letter))
  0

proc showMessages*(computer: Computer; display: Display) =
  ## Take over the pages with a message, for what is still the original's.
  proc takeOver(listing: Address; isLine: bool) =
    computer.standInFor(listing, proc (computer: Computer; registers: Registers): int32 =
      int32(computer.show(display, registers, isLine)))
  takeOver(messageAt, isLine = false)
  takeOver(lineAt, isLine = true)
