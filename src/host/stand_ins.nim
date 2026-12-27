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

func readByte*(registers: Registers; register: Register): int =
  ## The same for the lowest quarter.
  int(cast[int8](registers[register] and 0xFF))

proc whileRestartable(computer: Computer; action: proc () {.gcsafe.}) =
  ## Do the port's own work. Nobody can save the computer in the middle of it: a snapshot that is
  ## made meanwhile holds the computer as it was when that began, so that it begins again.
  let isOutermost = computer.restart.isNone
  if isOutermost:
    computer.restart = some(Restart(registers: computer.processor.readRegisters,
                                    pageCounts: computer.memory.readPageCounts))
  action()
  if isOutermost: computer.restart = none(Restart)

proc standInForPart*(computer: Computer; start, finish: Address;
                     action: proc (computer: Computer) {.gcsafe.}) =
  ## Do the work of a part of a routine from now on: when the program gets to the listing address
  ## `start`, it goes on at `finish` with the same registers.
  computer.onReaching(start, proc (computer: Computer) =
    let registers = computer.processor.readRegisters
    computer.whileRestartable(proc () = computer.action)
    computer.processor.writeRegisters(registers)
    computer.processor[eip] = finish.listed)

proc standInFor*(computer: Computer; listing: Address; standIn: StandIn; stackArguments = 0) =
  ## Do the work of the routine at a listing address from now on.
  computer.onReaching(listing, proc (computer: Computer) =
    let registers = computer.processor.readRegisters
    var answer: int32
    computer.whileRestartable(proc () = answer = computer.standIn(registers))
    computer.processor.writeRegisters(registers)
    computer.processor[eax] = cast[uint32](answer)
    computer.returnFromRoutine(stackArguments))
