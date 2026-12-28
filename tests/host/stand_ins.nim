## Routines of the original that the port does itself.

import std/options
import original_saves/[addresses, original_memory]
import computer, controls, processor

type StandIn* = proc (computer: Computer; registers: Registers): int32 {.gcsafe.}
  ## Does the work of a routine that got these registers, and returns its result.

type StandInWithoutResult* = proc (computer: Computer; registers: Registers) {.gcsafe.}
  ## The same for a routine whose result nobody needs.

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

proc remember*(computer: Computer; places: openArray[MemoryPlace]) =
  ## Keep what is there, as the work of the port that has begun changes it before it is done. A game
  ## that is saved meanwhile has it as it was.
  for (address, size) in places:
    computer.restart.get.memory.add (address, computer.memory.readBytes(address, size))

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

proc standInFor*(computer: Computer; listing: Address; standIn: StandInWithoutResult;
                 stackArguments = 0) =
  ## The same for a routine whose result nobody needs. It is 0.
  computer.standInFor(listing, stackArguments = stackArguments,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    computer.standIn(registers)
    0)

proc takeOverAt*(computer: Computer; listing: Address; action: proc () {.gcsafe.}) =
  ## Do `action` whenever the program gets to a listing address. It has to say where the program
  ## goes on, with `beginRoutine`.
  computer.onReaching(listing, proc (computer: Computer) = computer.whileRestartable(action))

proc continueAt*(computer: Computer; listing: Address; register: Register; number: int) =
  ## A part of a long work is done. A game that is saved from now on does not begin it again, but
  ## goes on at a listing address, with a number in a register that says what is next.
  computer.processor[register] = uint32(number)
  computer.processor[eip] = listing.listed
  computer.restart = some(Restart(registers: computer.processor.readRegisters,
                                  pageCounts: computer.memory.readPageCounts))

proc beginRoutine*(computer: Computer; listing: Address; registers: openArray[(Register, int)];
                   returnsTo: Address) =
  ## Let the program go on with a routine, and after it at a listing address. Nobody waits for it,
  ## so the computer can be saved in the middle of it like in any other routine of the program.
  let stack = computer.processor[esp] - 4
  computer.memory.write(stack, returnsTo.listed)
  computer.processor[esp] = stack
  for (register, value) in registers: computer.processor[register] = uint32(value and 0xFFFFFFFF)
  computer.processor[eip] = listing.listed
