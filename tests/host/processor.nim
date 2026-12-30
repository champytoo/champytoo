## An x86 processor in 32-bit protected mode, emulated, and where things are in its memory.

import std/os
import original_saves/original_memory

export original_memory

# --- Layout ---
# Where things are that only the running original has in its memory, and no saved game.

type
  PageCounts* = array[4, uint8]
    ## How many pages of each kind are open, one on top of the other.
  Segment* = object
    ## One of the segments the program runs with, as DOS/4GW sets them up.
    selector*: uint16
    base*: Address

const
  # The first megabyte: BIOS data, DOS memory and the window to the graphics card.
  lowSize* = 0x110000'u32
  tickCounter* = 0x46C'u32      ## the BIOS clock
  routineReturned* = 0x500'u32  ## a called routine returns here
  mouseReturned* = 0x510'u32    ## the program's mouse handler returns here
  textPlace* = 0x700'u32        ## a text for the program to draw
  messagePlace* = 0x900'u32     ## the title and the words of a message
  descriptorTable* = 0x800'u32
  dosMemoryStart* = 0x20000'u32
  videoWindow* = 0xA0000'u32    ## one bank of the picture

  codeSegment* = Segment(selector: 0x08, base: 0)
  dataSegment* = Segment(selector: 0x10, base: 0)
  prefixSegment* = Segment(selector: 0x18, base: 0x1000)       ## DOS's program segment prefix
  environmentSegment* = Segment(selector: 0x20, base: 0x1200)

func toListed*(address: Address): Address =
  ## The listing address of a place in memory, for messages.
  address - 0.listed

# --- Unicorn ---
# The few functions of the Unicorn emulator library that `processor` needs.
#
# `tools/setup.sh` puts the library in place.

const library = currentSourcePath.parentDir.parentDir.parentDir / "work" / "lib" /
    (when defined(macosx): "libunicorn.2.dylib" else: "libunicorn.so.2")

type
  Engine* = distinct pointer
  HookHandle* = csize_t
  DescriptorTable* = object
    selector*: uint16
    base*: uint64
    limit*, flags*: uint32
  PageEntry* = object
    address*: uint64
    rights*: cint

{.push importc, cdecl, dynlib: library.}
proc uc_open*(architecture, mode: cint; engine: ptr Engine): cint
proc uc_close*(engine: Engine): cint
proc uc_strerror*(code: cint): cstring
proc uc_mem_map_ptr*(engine: Engine; address, size: uint64; rights: uint32; at: pointer): cint
proc uc_reg_read*(engine: Engine; number: cint; value: pointer): cint
proc uc_reg_write*(engine: Engine; number: cint; value: pointer): cint
proc uc_emu_start*(engine: Engine; first, last, timeout: uint64; count: csize_t): cint
proc uc_emu_stop*(engine: Engine): cint
proc uc_ctl*(engine: Engine; control: uint32): cint {.varargs.}
proc uc_hook_add*(engine: Engine; hook: ptr HookHandle; kind: cint; callback, data: pointer;
                  first, last: uint64): cint {.varargs.}
{.pop.}

# --- Processor ---
# An x86 processor in 32-bit protected mode, emulated.

type
  Register* = enum
    ## Named and numbered as in Unicorn. The parts of a register have names of their own.
    ah = 1, al = 2, ax = 3, bh = 4, bl = 5, bx = 8, ch = 9, cl = 10, cs = 11, cx = 12, dh = 13,
    di = 14, dl = 16, ds = 17, dx = 18, eax = 19, ebp = 20, ebx = 21, ecx = 22, edi = 23,
    edx = 24, eflags = 25, eip = 26, es = 28, esi = 29, esp = 30, fpsw = 31, fs = 32, gs = 33,
    si = 45, ss = 49, fpcw = 246, fptag = 247
  Flag* = enum
    ## A bit of `eflags`.
    carry = 0x1, zero = 0x40
  Registers* = array[10, uint32]
    ## The values of `generalRegisters`, to go on where something was interrupted.
  ProcessorState = object
    engine: Engine
    codeRanges: seq[Slice[Address]]
    isStopped: bool ## and not only cut short by the end of a run inside of this one
    runs*: int ## that have begun so far
  Processor* = ref ProcessorState
  ProcessorError* = object of CatchableError

const
  x86 = 4
  protectedMode = 4
  descriptorTableRegister = 243
  allRights = 7
  dataRights = 3 ## read and write, but not run
  decidePages = 0x4400000C'u32 ## the control that lets a hook say what a page is

  nowhere = 1'u32 ## where no program gets to

  # What a hook can watch. One for access to missing memory would make every write six times
  # slower; `run` reports such access anyway.
  interruptHook = 1
  instructionHook = 2
  codeHook = 4
  pageHook = 0x20000
  inInstruction = 218
  outInstruction = 500

  generalRegisters* = [eax, ebx, ecx, edx, esi, edi, ebp, esp, eip, eflags]

proc check(code: cint) =
  ## Raise the library's own message unless `code` says that all went well.
  if code != 0: raise newException(ProcessorError, $uc_strerror(code))

proc `=destroy`(processor: ProcessorState) =
  if pointer(processor.engine) != nil: discard uc_close(processor.engine)
  `=destroy`(processor.codeRanges)

proc newProcessor*(): Processor =
  ## A processor without any memory yet.
  result = Processor()
  check uc_open(x86, protectedMode, addr result.engine)

proc map*(processor: Processor; address, size: Address; at: pointer) =
  ## Let the program use `size` bytes at `address`; they live at `at`.
  check uc_mem_map_ptr(processor.engine, address, size, allRights, at)

proc `[]`*(processor: Processor; register: Register): uint32 =
  ## The value of a register, or of a part of one.
  var value: uint64
  check uc_reg_read(processor.engine, cint(register), addr value)
  uint32(value and 0xFFFFFFFF'u64)

proc `[]=`*(processor: Processor; register: Register; value: uint32) =
  ## Change a register, or a part of one, which leaves the rest of it alone.
  var wide = uint64(value)
  check uc_reg_write(processor.engine, cint(register), addr wide)

proc setFlag*(processor: Processor; flag: Flag; on: bool) =
  ## Set or clear a flag.
  let others = processor[eflags] and not uint32(flag)
  processor[eflags] = if on: others or uint32(flag) else: others

proc readRegisters*(processor: Processor): Registers =
  ## The general registers, to put them back later.
  result = default(Registers)
  for i, register in generalRegisters: result[i] = processor[register]

proc writeRegisters*(processor: Processor; registers: Registers) =
  ## Put back what `readRegisters` gave.
  for i, register in generalRegisters: processor[register] = registers[i]

proc useDescriptors*(processor: Processor; address: Address; size: Natural) =
  ## Take the segments from the table at `address`.
  var table = DescriptorTable(base: address, limit: uint32(size - 1))
  check uc_reg_write(processor.engine, descriptorTableRegister, addr table)

type
  InterruptHook* = proc (engine: Engine; number: uint32; data: pointer) {.cdecl.}
  CodeHook* = proc (engine: Engine; address: uint64; size: uint32; data: pointer) {.cdecl.}
  PortReadHook* = proc (engine: Engine; port: uint32; size: cint; data: pointer): uint32 {.cdecl.}
  PortWriteHook* = proc (engine: Engine; port: uint32; size: cint; value: uint32;
                         data: pointer) {.cdecl.}

proc addHook(processor: Processor; kind: cint; callback, data: pointer; first = 1'u64;
             last = 0'u64; instruction = 0.cint) =
  ## Let the library call `callback`. With `first` after `last`, addresses do not matter.
  var handle: HookHandle
  check uc_hook_add(processor.engine, addr handle, kind, callback, data, first, last, instruction)

proc onInterrupt*(processor: Processor; data: pointer; hook: InterruptHook) =
  ## Call `hook`, with `data`, for each interrupt of the program.
  processor.addHook(interruptHook, hook, data)

proc onCode*(processor: Processor; address: Address; data: pointer; hook: CodeHook) =
  ## Call `hook`, with `data`, each time the program is about to run what is at `address`.
  processor.addHook(codeHook, hook, data, address, address)

proc onPortRead*(processor: Processor; data: pointer; hook: PortReadHook) =
  ## Let `hook` answer when the program reads a port.
  processor.addHook(instructionHook, hook, data, instruction = inInstruction)

proc onPortWrite*(processor: Processor; data: pointer; hook: PortWriteHook) =
  ## Call `hook` when the program writes to a port.
  processor.addHook(instructionHook, hook, data, instruction = outInstruction)

proc describePage(engine: Engine; address: uint64; kind: cint; entry: ptr PageEntry;
                  data: pointer): bool {.cdecl.} =
  ## Tell Unicorn whether the page at `address` may hold code.
  let processor = cast[Processor](data)
  entry.address = address
  entry.rights = dataRights
  for codeRange in processor.codeRanges:
    if Address(address) in codeRange: entry.rights = allRights
  true

proc expectCode*(processor: Processor; ranges: varargs[Slice[Address]]) =
  ## Say where the program's code is; everything else is data. Unicorn looks for changed code after
  ## every write to a page that may hold some, and such writes are six times slower.
  processor.codeRanges = @ranges
  check uc_ctl(processor.engine, decidePages, 1.cint)
  processor.addHook(pageHook, describePage, cast[pointer](processor))

proc stop*(processor: Processor) =
  ## End the current `run` before the next instruction.
  processor.isStopped = true
  check uc_emu_stop(processor.engine)

proc run*(processor: Processor; first: Address; last = nowhere) =
  ## Run from `first` until `last`, or until `stop`. Raises if the program breaks. A hook may do
  ## this too, inside of another run.
  inc processor.runs
  processor.isStopped = false
  var place = first
  while true:
    check uc_emu_start(processor.engine, place, last, 0, 0)
    if processor.isStopped: break
    place = processor[eip]
    if place == last: break # otherwise a run inside of this one has ended, and this one goes on
  processor.isStopped = false

proc stopHere(engine: Engine; address: uint64; size: uint32; data: pointer) {.cdecl.} =
  cast[Processor](data).stop

proc endRunsAt*(processor: Processor; address: Address) =
  ## Let each run end there. With `last` instead, Unicorn throws away its translation of that place
  ## every time and makes another. After about three million it has no room left for them, and what
  ## it does then breaks the runs outside of the current one.
  processor.onCode(address, cast[pointer](processor), stopHere)
