## Call a routine of the original that returns a number with a fraction.
##
## It leaves the number in the processor's unit for these, from where a bit of machine code stores
## it. The code and the number are put where texts for drawing go otherwise.

import ../original_saves/[guest_memory, layout]
import computer, processor

const
  codePlace = textPlace
  numberPlace = textPlace + 0x10
  callRoutine = "\xFF\xD1" ## call ecx
  storeNumber = "\xDD\x1D" ## fstp qword, to the address that follows
  goBack = "\xC3" ## ret

func halves*(number: float): array[2, int] =
  ## A number with a fraction, as it is put on the stack.
  let parts = cast[array[2, int32]](number)
  [int(parts[0]), int(parts[1])]

proc callForFraction*(computer: Computer; listing: Address;
                      registers: openArray[(Register, int)]): float =
  ## Call a routine by its listing address, with any registers but `ecx`.
  computer.memory.writeBytes(codePlace, callRoutine & storeNumber)
  let afterCode = codePlace + uint32(callRoutine.len + storeNumber.len)
  computer.memory.write(afterCode, numberPlace)
  computer.memory.writeBytes(afterCode + 4, goBack)
  computer.call(codePlace.toListed, @registers & (ecx, int(listing.listed)))
  computer.memory.read(numberPlace, float64)
