## The original running: its program in the computer, on a thread of its own.
##
## With `start` it runs beside the caller, as the app wants it. With `resume` only one of the two
## runs at a time: the caller waits until the original calls `pause` or ends.

import std/[locks, options, strutils]
import mode/game_shelf
import original_saves/[guest_memory, layout, stored_games]
import bios, clock, computer, disk, dos, executable, extender, fixes, mouse, own_pages, processor,
    shortcuts, stack_checks
import sim/bugs
from unicorn import Engine

type
  Phase = enum
    notStarted, running, paused, over
  Original* = ref object
    computer*: Computer
    program*: Program
    thread: Thread[pointer]
    phase: Phase
    turn: Lock ## held to look at the phase or change it
    phaseChanged: Cond
    task: proc () {.gcsafe.} ## what `perform` wants done
    abandoned: bool
  OriginalOptions* = object
    arguments*: string ## the command line
    keptBugs*: set[Bug] ## that the port's pages and rules are to have, for comparing
    losesNames*: bool ## after 32767 of them, as it does by itself
    takesShortcuts* = true ## through the slowest loops, which gives the same results
    showsOwnPages* = true ## the port's instead of the original's
    watch*: Watch ## what is on them
    format* = latest
      ## of the program to run, and of its saved games. All others run as they are, only to compare
      ## their games: nothing of the port fits them.
  Abandoned = object of CatchableError
    ## Raised on the original's thread to end it.

const
  programNames: array[OriginalProgram, string] = ["cm2e16.exe", "cm2e8.exe"]
  interruptsOn = 0x202
  descriptorSize = 8'u32
  readableCode = 0x9B'u32
  writableData = 0x93'u32
  wholeMemory = 0xFFFFFFFF'u32
  segmentLimit = 0xFFFF'u32
  mouseFinished = 0xF0 ## an interrupt of the host's own, behind the program's mouse handler

  # Where the program waits for the mouse handler to change the button, without asking DOS for
  # anything: a loop at the end of dragging, and the routine that every other such loop calls.
  buttonWaits: array[GameVersion, array[OriginalProgram, array[2, uint32]]] = [
    [[0x17DCD'u32, 0x135FC], [0x17DCD'u32, 0x135FC]],
    [[0x17E81'u32, 0x1367C], [0x17E91'u32, 0x1368C]]]

func writeDescriptor(memory: GuestMemory; segment: Segment; limit, access: uint32) =
  ## Describe a segment in the processor's own packed form.
  let address = descriptorTable + segment.selector
  let large = limit > 0xFFFFF
  let size = if large: limit div pageSize else: limit
  let flags = if large: 0xC0'u32 else: 0x40
  memory.write(address, (size and 0xFFFF) or (segment.base shl 16))
  memory.write(address + 4, ((segment.base shr 16) and 0xFF) or (access shl 8) or
                            ((flags or (size shr 16)) shl 16) or (segment.base and 0xFF000000'u32))

proc prepareSegments(computer: Computer) =
  ## Give the program the flat segments DOS/4GW gives it.
  computer.memory.writeDescriptor(codeSegment, wholeMemory, readableCode)
  computer.memory.writeDescriptor(dataSegment, wholeMemory, writableData)
  computer.memory.writeDescriptor(prefixSegment, segmentLimit, writableData)
  computer.memory.writeDescriptor(environmentSegment, segmentLimit, writableData)
  computer.processor.useDescriptors(descriptorTable,
                                    environmentSegment.selector + descriptorSize)
  computer.processor[cs] = codeSegment.selector
  for register in [ds, ss, fs, gs]: computer.processor[register] = dataSegment.selector
  computer.processor[es] = prefixSegment.selector

proc prepareProgram(computer: Computer; program: Program; arguments: string) =
  ## Lay out what DOS leaves in memory for a starting program.
  computer.memory.write(prefixSegment.base + 0x2C, environmentSegment.selector)
  computer.memory.writeBytes(prefixSegment.base + 0x80,
                             char(arguments.len + 1) & " " & arguments & "\r")
  computer.memory.writeBytes(environmentSegment.base, "PATH=C:\\\0\0\1\0C:\\CM2.EXE\0")
  computer.memory.writeBytes(routineReturned, "\xCC")
  computer.memory.writeBytes(mouseReturned, "\xCD" & char(mouseFinished))
  computer.processor[esp] = program.stack
  computer.processor[eflags] = interruptsOn

proc mapMemory(computer: Computer; program: Program) =
  ## Show the program the three parts of memory it may use; anything else is a mistake.
  let programEnd = (program.top div pageSize + 2) * pageSize
  for part in [0'u32 ..< lowSize, program.base ..< programEnd, heapStart ..< memorySize]:
    let size = part.b - part.a + 1
    computer.processor.map(part.a, size, computer.memory.place(part.a, int(size)))
  computer.processor.expectCode(0'u32 ..< pageSize, program.base ..< program.codeEnd)

proc serveInterrupt(engine: Engine; number: uint32; data: pointer) {.cdecl.} =
  guard(computer, data):
    case number
    of 0x10: computer.serveVideo
    of 0x16: computer.serveKeyboard
    of 0x17: computer.servePrinter
    of 0x21: computer.serveDos
    of 0x31: computer.serveExtender
    of 0x33: computer.serveMouse
    of mouseFinished: computer.finishMouse
    else: computer.stop(failed, "interrupt " & number.toHex(2) & " at " & computer.describePlace)
    computer.finishAnswer

proc waitForButton(computer: Computer) =
  ## The program asks for nothing here, but it does wait for the player.
  computer.ask
  computer.deliverMouse
  computer.finishAnswer

proc answerPortRead(engine: Engine; port: uint32; size: cint; data: pointer): uint32 {.cdecl.} =
  result = 0
  guard(computer, data): result = computer.readPort(port)

proc answerPortWrite(engine: Engine; port: uint32; size: cint; value: uint32;
                     data: pointer) {.cdecl.} =
  guard(computer, data): computer.writePort(port, size, value)

proc addHooks(computer: Computer; format: SaveFormat) =
  ## Connect the processor to the services.
  let data = cast[pointer](computer)
  computer.processor.onInterrupt(data, serveInterrupt)
  computer.processor.onPortRead(data, answerPortRead)
  computer.processor.onPortWrite(data, answerPortWrite)
  computer.processor.endRunsAt(routineReturned)
  for place in buttonWaits[format.version][format.program]:
    computer.onReaching(place, waitForButton)

proc newOriginal*(disk: Disk; clock: Clock; options = OriginalOptions()): Original =
  ## The original, ready to start, with the program that is on the disk.
  let isLatest = options.format == latest
  let (programName, version) = (programNames[options.format.program], $options.format.version)
  let path = disk.findPath(programName)
  if path.isNone: raise newException(IOError, "there is no " & programName.toUpperAscii)
  let program = readFile(path.get)
  if version notin program:
    raise newException(IOError, programName.toUpperAscii &
        " is another version; install the official patch, v" & version)
  let computer = newComputer(disk, clock)
  result = Original(computer: computer, program: computer.memory.load(program))
  if isLatest: computer.memory.removeStackChecks(result.program)
  computer.mapMemory(result.program)
  computer.prepareSegments
  computer.prepareProgram(result.program, options.arguments)
  computer.processor[eip] = result.program.entry
  computer.addHooks(options.format)
  computer.watch = options.watch # before the port's pages, which it sees
  if isLatest:
    if not options.losesNames: computer.keepNames
    if options.takesShortcuts: computer.takeShortcuts
    if options.showsOwnPages: computer.standInForAll(options.keptBugs)
  initLock(result.turn)
  initCond(result.phaseChanged)

proc run(computer: Computer): Ending =
  ## Let the program run from where it is until something ends it.
  computer.ending = none(Ending)
  try:
    computer.processor.run(computer.processor[eip])
    computer.ending.get(Ending(reason: returned))
  except ProcessorError:
    let message = getCurrentExceptionMsg() & " at " & computer.describePlace
    computer.ending.get(Ending(reason: failed, message: message))

proc change(original: Original; phase: Phase) =
  ## Tell the other thread about the new phase. The caller holds the turn.
  original.phase = phase
  original.phaseChanged.broadcast

proc pause*(original: Original) =
  ## On the original's thread, when it has asked for something: wait until `resume` is called.
  while true:
    var task: proc () {.gcsafe.}
    withLock original.turn:
      if original.task == nil:
        original.change(paused)
        while original.phase == paused: original.phaseChanged.wait(original.turn)
      swap(task, original.task)
    if original.abandoned: raise newException(Abandoned, "nobody plays any more")
    if task == nil: return
    task()

proc runThread(data: pointer) {.thread.} =
  let original = cast[Original](data)
  var ending: Ending
  try:
    if original.task != nil: original.pause # it comes before anything else
    ending = original.computer.run
  except CatchableError:
    let message = getCurrentExceptionMsg()
    ending = original.computer.ending.get(Ending(reason: failed, message: message))
  withLock original.turn:
    original.computer.ending = some(ending)
    original.change(over)

proc start*(original: Original) =
  ## Let the original run beside the caller, from its beginning.
  original.phase = running
  GC_ref(original) # until `close`. The thread cannot do that: it is a part of the original
  createThread(original.thread, runThread, cast[pointer](original))

proc resume*(original: Original): Option[Ending] =
  ## Let the original run, and wait until it pauses, or until it ends: then return why.
  let isNew = original.phase == notStarted
  if isNew: original.start
  result = none(Ending)
  withLock original.turn:
    # A new one may have paused already, when this thread was slow to get here.
    if original.phase == paused and not isNew: original.change(running)
    while original.phase == running: original.phaseChanged.wait(original.turn)
    if original.phase == over: result = original.computer.ending

proc perform*(original: Original; task: proc () {.gcsafe.}) =
  ## Let the thread of the paused or new original do `task`, which may call the original's
  ## routines. Waits until that is done, or until the original pauses in it.
  original.task = task
  let ending = original.resume
  if ending.isSome: raise newException(CatchableError, ending.get.message)

proc finalEnding*(original: Original): Option[Ending] =
  ## Why the original has ended, if it has.
  result = none(Ending)
  withLock original.turn:
    if original.phase == over: result = original.computer.ending

proc close*(original: Original) =
  ## Give up a paused original, and the memory it runs in.
  if original.abandoned: return
  original.abandoned = true
  if original.phase == paused: discard original.resume
  if original.phase == over:
    joinThread(original.thread)
    GC_unref(original)
  original.task = nil
  original.computer.forgetSteps
