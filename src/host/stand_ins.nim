## Routines of the original that the port does itself.

import std/options
import computer, controls, layout, processor

type StandIn* = proc (computer: Computer; registers: Registers): int32 {.gcsafe.}
  ## Does the work of a routine that got these registers, and returns its result.

func `[]`*(registers: Registers; register: Register): uint32 =
  ## The value that a register had.
  for i, other in generalRegisters:
    if other == register: return registers[i]
  raise newException(KeyError, $register & " is not kept")

func readShort*(registers: Registers; register: Register): int =
  ## The number that a routine takes from the lower half of a register. It can be negative.
  int(cast[int16](registers[register] and 0xFFFF))

proc standInFor*(computer: Computer; listing: Address; standIn: StandIn; stackArguments = 0) =
  ## Do the work of the routine at a listing address from now on.
  ##
  ## Nobody can save the computer in the middle of the port's own work. A snapshot that is made
  ## meanwhile holds the computer as it was when that began, so that it begins again.
  computer.onReaching(listing, proc (computer: Computer) =
    let registers = computer.processor.readRegisters
    let isOutermost = computer.restart.isNone
    if isOutermost:
      computer.restart = some(Restart(registers: registers,
                                      pageCounts: computer.memory.readPageCounts))
    let answer = computer.standIn(registers)
    computer.processor.writeRegisters(registers)
    computer.processor[eax] = cast[uint32](answer)
    computer.returnFromRoutine(stackArguments)
    if isOutermost: computer.restart = none(Restart))
