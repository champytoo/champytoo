## The PC that the original believes it runs on, and how ChampyToo does something in its place.

import std/[options, strutils, tables]
import addresses, devices, processor
import original_saves/original_memory
import ui/display

export display

# --- Computer ---
# The PC that the original believes it runs on: its parts, and what they have in common.

type
  Recalled* = object of CatchableError
    ## Raised where ChampyToo waits for a routine, when the player has gone back to an earlier page.
  Step* = proc (computer: Computer) {.gcsafe.}
    ## What to do when the program gets to a place.
  Watch* = proc (computer: Computer; display: Display): Display {.gcsafe.}
    ## Puts a display of its own in front of the one of the host.
  Computer* = ref object
    processor*: Processor
    memory*: OriginalMemory
    disk*: Disk
    openFiles*: Table[uint16, DiskFile] ## by the handle that the program knows
    searchResult*: Address ## where DOS puts what a search for a file finds
    clock*: Clock
    input*: Input
    card*: GraphicsCard
    dosMemoryTop*: Address
    ending*: Option[Ending]
    unanswered*: CountTable[string] ## requests that nothing here answers
    onRequest*: Step
      ## Called when the program asks for input: the moment to give it some.
    onTime*: Step ## called when the program reads the time
    typed*: Option[string] ## the text so far, while the player is asked to type one
    steps: Table[Address, Step] ## see `onReaching`
    isDoneAt: Option[Address] ## where the step was done already when the program gets there next
    canRecall: bool ## see `untilRecalled`
    isRecalled: bool ## and now it leaves all that it was doing there
    onAnswered: proc () {.gcsafe.} ## see `whenAnswered`
    turns*: int
      ## Goes up whenever the program has done something, so that what ChampyToo knew of the memory
      ## may be old.
    watch*: Watch ## what ChampyToo shows, if somebody wants to
    onEvent*: proc (text: string) {.gcsafe.} ## called with each notable event, for a log

proc newComputer*(disk: Disk; clock: Clock): Computer =
  ## A computer without a program.
  result = Computer(processor: newProcessor(), memory: newOriginalMemory(), disk: disk,
                    clock: clock, input: newInput(), dosMemoryTop: dosMemoryStart)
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

proc addStep*(computer: Computer; listing: Address; step: Step) =
  ## Do `step` at such an address before all that is done there already.
  let earlier = computer.steps.getOrDefault(listing.listed)
  computer.onReaching(listing, proc (computer: Computer) =
    step(computer)
    if earlier != nil: earlier(computer))

proc pass*(computer: Computer; listing: Address) =
  ## Do the step of an address that ChampyToo gets to in its own way.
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
  ## Leave all that goes on at once, up to where ChampyToo said `untilRecalled`, if it did.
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

# --- Fraction calls ---
# Call a routine of the original that returns a number with a fraction.
#
# It leaves the number in the processor's unit for these, from where a bit of machine code stores
# it. The code and the number are put where texts for drawing go otherwise.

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

# --- Stand ins ---
# Routines of the original that ChampyToo does itself.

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

proc standInForPart*(computer: Computer; start, finish: Address;
                     action: proc (computer: Computer) {.gcsafe.}) =
  ## Do the work of a part of a routine from now on: when the program gets to the listing address
  ## `start`, it goes on at `finish` with the same registers.
  computer.onReaching(start, proc (computer: Computer) =
    let registers = computer.processor.readRegisters
    computer.action
    computer.processor.writeRegisters(registers)
    computer.processor[eip] = finish.listed)

proc standInFor*(computer: Computer; listing: Address; standIn: StandIn; stackArguments = 0) =
  ## Do the work of the routine at a listing address from now on.
  computer.onReaching(listing, proc (computer: Computer) =
    let registers = computer.processor.readRegisters
    let answer = computer.standIn(registers)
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
  computer.onReaching(listing, proc (computer: Computer) = action())

proc beginRoutine*(computer: Computer; listing: Address; registers: openArray[(Register, int)];
                   returnsTo: Address) =
  ## Let the program go on with a routine, and after it at a listing address. Nobody waits for it.
  let stack = computer.processor[esp] - 4
  computer.memory.write(stack, returnsTo.listed)
  computer.processor[esp] = stack
  for (register, value) in registers: computer.processor[register] = uint32(value and 0xFFFFFFFF)
  computer.processor[eip] = listing.listed

# --- Fixes ---
# A bug of the original that is fixed while it runs.

const
  widenNameNumber = 0x1BA6B'u32
  widenSize = 3 ## bytes of the instruction there

proc widenName(computer: Computer) =
  ## Look up a name by its whole number. The original takes the number as signed, so that names from
  ## 32768 on turned into other texts or none when a save was restored. The number for "not found"
  ## stays negative.
  let number = computer.processor[ax]
  let isKnown = number < computer.memory.read(nameCountAt, uint32)
  computer.processor[edx] = if isKnown or number < 0x8000: number else: number or 0xFFFF0000'u32
  computer.processor[eip] = computer.processor[eip] + widenSize

proc keepNames*(computer: Computer) = computer.onReaching(widenNameNumber, widenName)
  ## Fix it.
