## The PC that the original believes it runs on: its parts, and what they have in common.

import std/[options, strutils, tables]
import ../ui/[display, ending]
import clock, disk, graphics_card, guest_memory, input, layout, processor
from unicorn import Engine
export ending

type
  Recalled* = object of CatchableError
    ## Raised where the port waits for a routine, when the player has gone back to an earlier page.
  Step* = proc (computer: Computer) {.gcsafe.}
    ## What to do when the program gets to a place.
  PageCounts* = array[4, uint8]
    ## How many pages of each kind are open, one on top of the other.
  Restart* = object
    ## Where the computer goes on after a snapshot from the middle of the port's own work.
    registers*: Registers
    pageCounts*: PageCounts
    memory*: seq[tuple[address: Address, contents: string]]
      ## what else was there, if the work changes what it began with before it is done
  Watch* = proc (computer: Computer; display: Display): Display {.gcsafe.}
    ## Puts a display of its own in front of the one of the host.
  Computer* = ref object
    processor*: Processor
    memory*: GuestMemory
    disk*: Disk
    openFiles*: Table[uint16, DiskFile] ## by the handle that the program knows
    searchResult*: Address ## where DOS puts what a search for a file finds
    clock*: Clock
    input*: Input
    card*: GraphicsCard
    heapTop*, dosMemoryTop*: Address
    ending*: Option[Ending]
    unanswered*: CountTable[string] ## requests that nothing here answers
    onRequest*: Step
      ## Called when the program asks for input: the moment to give it some.
    onTime*: Step ## called when the program reads the time
    typed*: Option[string] ## the text so far, while the player is asked to type one
    steps: Table[Address, Step] ## see `onReaching`
    isDoneAt: Option[Address] ## where the step was done already when the program gets there next
    restart*: Option[Restart] ## while the port does the work of a routine
    canRecall: bool ## see `untilRecalled`
    isRecalled: bool ## and now it leaves all that it was doing there
    onAnswered: proc () {.gcsafe.} ## see `whenAnswered`
    turns*: int
      ## Goes up whenever the program has done something, so that what the port knew of the memory
      ## may be old.
    watch*: Watch ## what the port shows, if somebody wants to
    onEvent*: proc (text: string) {.gcsafe.} ## called with each notable event, for a log

proc newComputer*(disk: Disk; clock: Clock): Computer =
  ## A computer without a program.
  result = Computer(processor: newProcessor(), memory: newGuestMemory(), disk: disk, clock: clock,
                    input: newInput(), heapTop: heapStart, dosMemoryTop: dosMemoryStart)
  result.card.init

proc log*(computer: Computer; words: varargs[string, `$`]) =
  ## Report a notable event.
  if computer.onEvent == nil: return
  var text = ""
  for word in words: text.add (if text.len > 0: " " else: "") & word
  computer.onEvent(text)

proc stop*(computer: Computer; reason: EndReason; message = "") =
  ## End the program after this instruction. The first reason counts.
  if computer.ending.isNone: computer.ending = some(Ending(reason: reason, message: message))
  computer.processor.stop

proc miss*(computer: Computer; request: string) =
  ## Count a request that nothing answers; the program goes on.
  if request notin computer.unanswered: computer.log("unanswered:", request)
  computer.unanswered.inc request

proc look*(computer: Computer) =
  ## Move the clock on and show the time where the BIOS would.
  computer.clock.look
  computer.memory.write(tickCounter, computer.clock.ticks)

proc ask*(computer: Computer) =
  ## The program is asking for input: move the clock and let the outside world act.
  computer.look
  computer.input.noteRequest
  if computer.onRequest != nil: computer.onRequest(computer)

proc whenAnswered*(computer: Computer; action: proc () {.gcsafe.}) =
  ## Do `action` once, as soon as the program has its answer to what it asked for. Only then can the
  ## computer be saved.
  computer.onAnswered = action

proc finishAnswer*(computer: Computer) =
  ## The program has its answer.
  if computer.onAnswered == nil: return
  let action = computer.onAnswered
  computer.onAnswered = nil
  action()

proc allocate*(computer: Computer; size: uint32): Option[Address] =
  ## The address of `size` new bytes, or none when the memory is full.
  let address = computer.heapTop
  if size > memorySize - address: return none(Address)
  computer.heapTop = (address + size + pageSize - 1) div pageSize * pageSize
  some address

proc describePlace*(computer: Computer): string =
  ## The listing address the program is at, for messages.
  computer.processor[eip].toListed.toHex.strip(trailing = false, chars = {'0'})

template guard*(computer: untyped; data: pointer; action: untyped) =
  ## Do `action` with the `computer` that a hook was given. No exception may cross into the library
  ## around it, so an error ends the program.
  let computer = cast[Computer](data)
  try: action
  except Recalled: computer.processor.stop
  except CatchableError, Defect:
    computer.stop(failed, getCurrentExceptionMsg() & " at " & computer.describePlace)

proc takeStep(engine: Engine; address: uint64; size: uint32; data: pointer) {.cdecl.} =
  guard(computer, data):
    let place = Address(address)
    if computer.isDoneAt == some(place):
      computer.isDoneAt = none(Address)
      return
    inc computer.turns
    let runs = computer.processor.runs
    computer.steps[place](computer)
    # The end of a run in the step cuts this one short, which then goes on from the same place.
    let isRepeated = computer.processor.runs > runs and computer.processor[eip] == place
    computer.isDoneAt = if isRepeated: some(place) else: none(Address)

proc onReaching*(computer: Computer; listing: Address; step: Step) =
  ## Do `step` each time the program gets to a listing address, before it goes on there. A step that
  ## changes `eip` lets the program go on elsewhere. It takes the place of an earlier step there.
  let isFirst = listing.listed notin computer.steps
  computer.steps[listing.listed] = step
  if isFirst: computer.processor.onCode(listing.listed, cast[pointer](computer), takeStep)

proc pass*(computer: Computer; listing: Address) =
  ## Do the step of an address that the port gets to in its own way.
  if listing.listed in computer.steps: computer.steps[listing.listed](computer)

proc forgetSteps*(computer: Computer) =
  ## Never do any of these steps again. They know the computer, which would never leave memory.
  computer.steps.clear
  computer.onAnswered = nil

proc returnFromRoutine*(computer: Computer; stackArguments = 0) =
  ## Where a routine of the program begins: go on where it was called from, as if it was done.
  let stack = computer.processor[esp]
  computer.processor[eip] = computer.memory.read(stack, Address)
  computer.processor[esp] = stack + 4 * uint32(1 + stackArguments)

const noRegisters*: array[0, (Register, int)] = []

func toArgument(value: int): uint32 =
  ## A number as the program expects it, whether it is an address or can be negative.
  uint32(value and 0xFFFFFFFF)

proc call*(computer: Computer; listing: Address; registers: openArray[(Register, int)];
           stackArguments: varargs[int]): int32 {.discardable.} =
  ## Call one of the program's routines, from its own thread, and return what it leaves in `eax`.
  ## Raises if the program ends meanwhile, or is recalled, so that nothing more is done for it.
  let before = computer.processor.readRegisters
  let stack = computer.processor[esp] - 4 * uint32(1 + stackArguments.len)
  computer.memory.write(stack, routineReturned)
  for i, argument in stackArguments:
    computer.memory.write(stack + 4 * uint32(i + 1), argument.toArgument)
  computer.processor[esp] = stack
  for (register, value) in registers: computer.processor[register] = value.toArgument
  computer.processor.run(listing.listed)
  inc computer.turns
  if computer.ending.isSome: raise newException(CatchableError, computer.ending.get.message)
  if computer.isRecalled: raise newException(Recalled, "the player went back")
  result = cast[int32](computer.processor[eax])
  computer.processor.writeRegisters(before)

proc recall*(computer: Computer) =
  ## Leave all that goes on at once, up to where the port said `untilRecalled`, if it did.
  if not computer.canRecall: return
  computer.isRecalled = true
  computer.processor.stop

proc untilRecalled*(computer: Computer; action: proc () {.gcsafe.}) =
  ## Do something which `recall` can end at any time.
  let before = computer.processor.readRegisters
  computer.canRecall = true
  try: action()
  except Recalled: computer.processor.writeRegisters(before)
  finally: (computer.canRecall, computer.isRecalled) = (false, false)
