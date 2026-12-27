## The PC that the original believes it runs on: its parts, and what they have in common.

import std/[options, tables]
import clock, disk, graphics_card, guest_memory, input, layout, processor

type
  EndReason* = enum
    returned, exited, failed
  Ending* = object
    ## Why the program stopped.
    reason*: EndReason
    message*: string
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
    onRequest*: proc (computer: Computer) {.gcsafe.}
      ## Called when the program asks for input: the moment to give it some.
    onTime*: proc (computer: Computer) {.gcsafe.} ## called when the program reads the time
    onAnswered: proc () {.gcsafe.} ## see `whenAnswered`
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
