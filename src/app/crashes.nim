## What happens when the system ends the program at once, for example because of a wrong access to
## memory: first somebody hears of it, and where in the program it was. Then the system goes on in
## its own way, so that its own report is made too.
##
## At such a moment nothing may ask for memory or wait for a lock, as the rest of the program may
## have stopped in the middle of either. So there are texts and files here that need neither.

import std/atomics
from system/ansi_c import c_abort

when defined(windows):
  import std/winlean
  from system/ansi_c import c_signal, SIGABRT
else: import std/[os, posix]

# --- Notes ---
# Texts of a fixed size.

type Note* = object
  ## What is too long for it is left out. There is always a 0 behind the text, as C wants it.
  letters: array[4000, char]
  length: int

func add*(note: var Note; text: openArray[char]) =
  for letter in text:
    if note.length < note.letters.high:
      note.letters[note.length] = letter
      inc note.length

func isEmpty*(note: Note): bool = note.length == 0

func add*(note: var Note; other: Note) = note.add other.letters.toOpenArray(0, other.length - 1)

func addNumber*(note: var Note; number: Natural; digits = 1) =
  ## Add a number with at least so many digits.
  if number >= 10 or digits > 1: note.addNumber(number div 10, digits - 1)
  note.add [char(ord('0') + number mod 10)]

func addHex(note: var Note; number: uint) =
  if number >= 16: note.addHex(number div 16)
  note.add ["0123456789ABCDEF"[number mod 16]]

func addFileName(note: var Note; path: cstring) =
  ## Add only the last part of a path.
  var start = 0
  for i, letter in path:
    if letter in {'/', '\\'}: start = i + 1
  note.add path.toOpenArray(start, path.len - 1)

func `$`*(note: Note): string =
  result = newStringOfCap(note.length)
  for letter in note.letters.toOpenArray(0, note.length - 1): result.add letter

# --- Files ---

when defined(windows):
  const utf8 = 65001

  proc toWide(page, flags: uint32; text: ptr char; length: int32; wide: ptr Utf16Char;
              most: int32): int32
      {.importc: "MultiByteToWideChar", stdcall, dynlib: "kernel32", discardable.}

  let errorOutput* = getStdHandle(STD_ERROR_HANDLE)

  proc createFile*(path: Note): Handle =
    ## A new file. If there can be none, what is written to it goes nowhere.
    var name: array[1000, Utf16Char]
    toWide(utf8, 0, addr path.letters[0], int32(path.length), addr name[0], int32(name.high))
    createFileW(cast[WideCString](addr name[0]), GENERIC_WRITE, FILE_SHARE_READ, nil, CREATE_ALWAYS,
                FILE_ATTRIBUTE_NORMAL, 0)

  proc write*(file: Handle; note: Note) =
    var written: int32
    discard writeFile(file, addr note.letters[0], int32(note.length), addr written, nil)

  proc close*(file: Handle) = discard closeHandle(file)
else:
  const errorOutput* = STDERR_FILENO

  proc createFile*(path: Note): cint =
    ## A new file. If there can be none, what is written to it goes nowhere.
    open(cast[cstring](addr path.letters[0]), O_WRONLY or O_CREAT or O_TRUNC, Mode(0o644))

  proc write*(file: cint; note: Note) = discard write(file, addr note.letters[0], note.length)

  proc close*(file: cint) = discard posix.close(file)

# --- Places ---
# Which routines are running, as addresses in memory. The system knows no names for them.

type
  Moment* = pointer ## what the system knows of a thread that it has interrupted
  Places* = object
    here*: pointer ## where exactly the thread is, if the system has said so
    callers: array[60, pointer] ## where it would go on then: the last call comes first
    count: int

func add*(places: var Places; caller: pointer) =
  if places.count < places.callers.len:
    places.callers[places.count] = caller
    inc places.count

iterator calls*(places: Places): pointer =
  ## The callers.
  for caller in places.callers.toOpenArray(0, places.count - 1): yield caller

when defined(windows):
  const header = "<windows.h>"

  type
    Context {.importc: "CONTEXT", header: header.} = object
      Rip, Rsp: uint64
      ContextFlags: uint32
    Entry {.importc: "RUNTIME_FUNCTION", header: header.} = object ## about a routine

  proc captureStackBackTrace(skipped, most: uint32; places: ptr pointer; hash: ptr uint32): uint16
      {.importc: "RtlCaptureStackBackTrace", stdcall, dynlib: "kernel32".}
  proc findEntry(place: uint64; start: var uint64; history: pointer): ptr Entry
      {.importc: "RtlLookupFunctionEntry", stdcall, dynlib: "kernel32".}
  proc leave(kind: uint32; start, place: uint64; entry: ptr Entry; context: ptr Context;
             data: var pointer; frame: var uint64; others: pointer): pointer
      {.importc: "RtlVirtualUnwind", stdcall, dynlib: "kernel32", discardable.}
  proc findStart(place: pointer; start: var pointer): pointer
      {.importc: "RtlPcToFileHeader", stdcall, dynlib: "kernel32", discardable.}
  proc findName(library: pointer; name: ptr char; most: uint32): uint32
      {.importc: "GetModuleFileNameA", stdcall, dynlib: "kernel32", discardable.}

  proc findPlace*(moment: Moment): Places =
    ## Where exactly it was.
    Places(here: cast[pointer](cast[ptr Context](moment).Rip))

  proc findCallers*(moment: Moment): Places =
    ## Go from each routine to the one that has called it.
    result = Places()
    var context = cast[ptr Context](moment)[]
    for _ in 1 .. result.callers.len:
      var (start, frame) = (0'u64, 0'u64)
      var data: pointer = nil
      let entry = findEntry(context.Rip, start, nil)
      if entry != nil: leave(0, start, context.Rip, entry, addr context, data, frame, nil)
      else: # it has nothing on the stack but the way back
        context.Rip = cast[ptr uint64](context.Rsp)[]
        context.Rsp += 8
      if context.Rip == 0: break
      result.add cast[pointer](context.Rip)

  proc findCallers*(): Places {.noinline.} =
    ## Those of whoever asks.
    result = Places()
    result.count = captureStackBackTrace(0, uint32(result.callers.len), addr result.callers[0],
                                         nil).int

  proc findLibrary(place: pointer; name: var Note): uint =
    ## The program or the library that a place is in: its name, and where it begins in memory.
    var start: pointer = nil
    findStart(place, start)
    var path: array[MAX_PATH, char]
    findName(start, addr path[0], uint32(path.high))
    name.addFileName(cast[cstring](addr path[0]))
    cast[uint](start)
else:
  type SharedObject {.importc: "Dl_info", header: "<dlfcn.h>".} = object
    dli_fbase: pointer
    dli_fname: cstring

  proc dladdr(place: pointer; found: var SharedObject): cint
      {.importc, header: "<dlfcn.h>", discardable.}

  proc findLibrary(place: pointer; name: var Note): uint =
    ## The program or the library that a place is in: its name, and where it begins in memory.
    var found = default(SharedObject)
    dladdr(place, found)
    if found.dli_fname != nil: name.addFileName(found.dli_fname)
    cast[uint](found.dli_fbase)

  when defined(android): # whose C library has no `backtrace` before version 13
    const (goesOn, isOver) = (cint(0), cint(5)) ## for the library

    proc placeOf(caller: pointer): uint {.importc: "_Unwind_GetIP", cdecl.}
    proc walk(step: proc (caller: pointer; places: ptr Places): cint {.cdecl, raises: [].};
              places: ptr Places): cint {.importc: "_Unwind_Backtrace", cdecl, discardable.}

    proc note(caller: pointer; places: ptr Places): cint {.cdecl.} =
      places[].add cast[pointer](placeOf(caller))
      if places.count == places.callers.len: isOver else: goesOn

    proc findCallers*(): Places {.noinline.} =
      ## Those of whoever asks.
      result = Places()
      walk(note, addr result)
  else:
    proc backtrace(places: ptr pointer; most: cint): cint {.importc, header: "<execinfo.h>".}

    proc findCallers*(): Places {.noinline.} =
      ## Those of whoever asks.
      result = Places()
      result.count = backtrace(addr result.callers[0], cint(result.callers.len)).int

  when defined(macosx):
    const (registers, place, link, frame) =
      when defined(arm64): ("_STRUCT_ARM_THREAD_STATE64", "__pc", "__lr", "__fp")
      else: ("_STRUCT_X86_THREAD_STATE64", "__rip", "__rip", "__rbp")
    type
      Registers {.importc: registers, header: "<sys/ucontext.h>".} = object
        place {.importc: place.}, link {.importc: link.}, frame {.importc: frame.}: uint64
      Machine {.importc: "_STRUCT_MCONTEXT", header: "<sys/ucontext.h>".} = object
        registers {.importc: "__ss".}: Registers
      Context {.importc: "ucontext_t", header: "<sys/ucontext.h>".} = object
        uc_mcontext: ptr Machine

    proc getStackEnd(thread: Pthread): pointer
        {.importc: "pthread_get_stackaddr_np", header: "<pthread.h>".}
    proc getStackSize(thread: Pthread): csize_t
        {.importc: "pthread_get_stacksize_np", header: "<pthread.h>".}

    proc findPlace*(moment: Moment): Places =
      ## Where exactly it was.
      Places(here: cast[pointer](cast[ptr Context](moment).uc_mcontext.registers.place))

    proc findCallers*(moment: Moment): Places =
      ## Go from each routine to the one that has called it. `backtrace` does not leave the stack on
      ## which it is asked, and last words have one of their own. A small routine only has the way
      ## back in a register, so that comes first.
      result = Places()
      let registers = addr cast[ptr Context](moment).uc_mcontext.registers
      let stackEnd = cast[uint64](getStackEnd(pthread_self()))
      let stackStart = stackEnd - getStackSize(pthread_self())
      result.add cast[pointer](registers.link)
      var frame = registers.frame
      # Each frame begins with two numbers of 8 bytes: where the one before is, and the way back.
      while frame in stackStart .. stackEnd - 16 and frame mod 8 == 0:
        let (before, back) = cast[ptr (uint64, uint64)](frame)[]
        result.add cast[pointer](back)
        if before <= frame: break
        frame = before
  else:
    const rip {.used.} = 16 ## which register of an Intel processor says where the program is
    type
      Machine {.importc: "mcontext_t", header: "<ucontext.h>".} = object
        when defined(arm64): pc: uint64
        else: gregs: array[rip + 1, uint64]
      Context {.importc: "ucontext_t", header: "<ucontext.h>".} = object
        uc_mcontext: Machine

    proc findPlace*(moment: Moment): Places =
      ## Where exactly it was.
      let machine = addr cast[ptr Context](moment).uc_mcontext
      Places(here: cast[pointer](when defined(arm64): machine.pc else: machine.gregs[rip]))

    proc findCallers*(moment: Moment): Places =
      ## The way back leads from here to what was interrupted. Only what is behind that counts.
      let (all, here) = (findCallers(), findPlace(moment).here)
      result = Places()
      for i in 0 ..< all.count:
        if all.callers[i] == here: result = Places()
        else: result.add all.callers[i]

proc addPlace(note: var Note; place: pointer) =
  ## Add a place as its distance from where the program begins in memory, as that is somewhere else
  ## each time. If it is in a library, the name of that stands before it.
  var name, own = Note()
  let start = findLibrary(place, name)
  if start != findLibrary(cast[pointer](addPlace), own):
    note.add name
    note.add "+"
  note.add "0x"
  note.addHex cast[uint](place) - start

proc add*(note: var Note; places: Places) =
  ## Add where it is, and who has called that.
  if places.here != nil:
    note.add " at "
    note.addPlace places.here
  if places.count == 0: return
  note.add ", called from"
  for caller in places.calls:
    note.add " "
    note.addPlace caller

# --- Crashes ---

type LastWords* = proc (cause: Note; moment: Moment) {.nimcall, gcsafe, raises: [].}
  ## What is done before the program ends.

var
  lastWords: LastWords
  isEnding: Atomic[bool]

func noted(text: string): Note =
  result = Note()
  result.add text

when defined(windows):
  const
    continueSearch = 0'i32 ## The system goes on as if nobody had listened.
    roomForLastWords = 128 * 1024 ## on a stack that is full
    allRegisters = 0x10000B'u32

  type
    ExceptionRecord {.importc: "EXCEPTION_RECORD", header: header.} = object
      ExceptionCode: uint32
    ExceptionPointers {.importc: "EXCEPTION_POINTERS", header: header.} = object
      ExceptionRecord: ptr ExceptionRecord
      ContextRecord: ptr Context
    Filter = proc (pointers: ptr ExceptionPointers): int32 {.stdcall, gcsafe, raises: [].}

  proc setFilter(filter: Filter): pointer
      {.importc: "SetUnhandledExceptionFilter", stdcall, dynlib: "kernel32", discardable.}
  proc setStackGuarantee(size: var uint32): WINBOOL
      {.importc: "SetThreadStackGuarantee", stdcall, dynlib: "kernel32", discardable.}
  proc captureContext(context: ptr Context)
      {.importc: "RtlCaptureContext", stdcall, dynlib: "kernel32".}
  proc getContext(thread: Handle; context: ptr Context): WINBOOL
      {.importc: "GetThreadContext", stdcall, dynlib: "kernel32".}

  proc sayLastWords(cause: Note; context: ptr Context) =
    ## Only once, also if something goes wrong meanwhile.
    if not isEnding.exchange(true): lastWords(cause, context)

  proc handleException(pointers: ptr ExceptionPointers): int32 {.stdcall.} =
    var cause = noted("exception 0x")
    cause.addHex pointers.ExceptionRecord.ExceptionCode
    sayLastWords(cause, pointers.ContextRecord)
    continueSearch

  proc handleAbort(signal: cint) {.noconv.} =
    var context {.noinit.}: Context
    captureContext(addr context)
    sayLastWords(noted("SIGABRT"), addr context)

  proc listen() =
    setFilter(handleException)
    c_signal(SIGABRT, handleAbort)

  proc coverThread*() =
    ## Each thread has to call this once, so that there is room for last words when its stack is
    ## full.
    var size = uint32(roomForLastWords)
    setStackGuarantee(size)

  proc lookInto*[T](thread: Thread[T]): Places =
    ## Where another thread is now, if that can be found out.
    result = Places()
    var context = default(Context)
    context.ContextFlags = allRegisters
    if suspendThread(thread.handle) < 0: return
    if getContext(thread.handle, addr context) != 0:
      result = findCallers(addr context)
      result.here = findPlace(addr context).here
    discard resumeThread(thread.handle)
else:
  const
    roomForLastWords = 128 * 1024 ## on a stack of their own, as that of the thread may be full
    mostSeconds = 10 ## for last words that wait for something after all, and for the end itself

  let crashSignals = [(SIGSEGV, "SIGSEGV"), (SIGBUS, "SIGBUS"), (SIGILL, "SIGILL"),
                      (SIGFPE, "SIGFPE"), (SIGABRT, "SIGABRT"), (SIGTRAP, "SIGTRAP")]

  var
    earlier: array[crashSignals.len, Sigaction] ## what the system does with these signals
    seen: Places
    isSeen: Atomic[bool]

  var sentByProcess {.importc: "SI_USER", header: "<signal.h>".}: cint

  type Handler = proc (signal: cint; info: ptr SigInfo; moment: pointer) {.noconv.}

  proc signalThread(thread: Pthread; signal: cint): cint
      {.importc: "pthread_kill", header: "<signal.h>".}

  proc handleCrash(signal: cint; info: ptr SigInfo; moment: pointer) {.noconv.} =
    ## The way out for the system is to try once more what has failed. A signal that was sent by
    ## somebody has to be sent again. The Mac does not always say so, and then the alarm ends the
    ## program.
    if isEnding.exchange(true):
      while true: discard pause() # another thread is ending the program
    discard alarm(mostSeconds)
    for i, (number, name) in crashSignals:
      if number == signal:
        lastWords(noted(name), moment)
        discard sigaction(signal, earlier[i])
    discard alarm(mostSeconds)
    if info.si_code <= 0 or info.si_code == sentByProcess or signal == SIGABRT:
      discard posix.`raise`(signal)

  proc handleLook(signal: cint; info: ptr SigInfo; moment: pointer) {.noconv.} =
    seen = findCallers(moment)
    seen.here = findPlace(moment).here
    isSeen.store(true)

  proc handleWith(handler: Handler): Sigaction =
    ## No other signal comes in between, but for the end of the patience.
    result = default(Sigaction)
    result.sa_flags = SA_SIGINFO or SA_ONSTACK
    result.sa_sigaction = handler
    discard sigfillset(result.sa_mask)
    discard sigdelset(result.sa_mask, SIGALRM)

  proc listen() =
    var action = handleWith(handleCrash)
    for i, (signal, _) in crashSignals:
      var before = default(Sigaction)
      discard sigaction(signal, action, before)
      # Android writes a report of its own. Elsewhere it is Nim that has listened before.
      if defined(android): earlier[i] = before

  proc coverThread*() =
    ## Each thread has to call this once, so that there is room for last words when its stack is
    ## full.
    let room = allocShared0(roomForLastWords)
    var (stack, before) = (Stack(ss_sp: room, ss_size: roomForLastWords), default(Stack))
    discard sigaltstack(stack, before)
    onThreadDestruction(proc () =
      var (none, mine) = (Stack(ss_flags: SS_DISABLE), default(Stack))
      discard sigaltstack(none, mine)
      deallocShared(room))

  proc lookInto*[T](thread: Thread[T]): Places =
    ## Where another thread is now, if that can be found out. Its own signal handler looks.
    const
      glance = 10 ## milliseconds between two looks at what the thread has answered
      mostGlances = 100
    var action = handleWith(handleLook)
    discard sigaction(SIGUSR2, action)
    isSeen.store(false)
    if signalThread(cast[Pthread](thread.handle), SIGUSR2) != 0: return Places()
    for _ in 1 .. mostGlances:
      if isSeen.load: return seen
      sleep(glance)
    Places()

proc listenForCrashes*(words: LastWords) =
  ## Let these words be said when the program crashes from now on, or if it has no memory left. This
  ## covers the thread that calls it.
  lastWords = words
  discard findCallers() # Linux loads what it needs for that when it is called for the first time
  coverThread()
  listen()
  outOfMemHook = proc () {.nimcall, gcsafe, raises: [], tags: [].} = c_abort()
