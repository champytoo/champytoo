## The services that the program asks DOS, the BIOS and the DOS extender for.

import std/[options, os, strutils, tables, times]
import computer, devices, processor
import io/records
import original_saves/original_memory

# --- Mouse ---
# The driver of the mouse. The program installs a handler, and is interrupted for each event.

const scale = 4 ## the program asks for a range of 2560 and divides by four

func toBits(buttons: set[MouseButton]): uint32 = cast[uint8](buttons)
func toBits(changes: set[MouseChange]): uint32 = cast[uint8](changes)
func toChanges(bits: uint32): set[MouseChange] = cast[set[MouseChange]](uint8(bits and 0x1F))

proc callHandler(computer: Computer; handler: MouseHandler; changes: set[MouseChange]) =
  ## Run the program's handler now; `finishMouse` later puts everything back.
  template cpu: untyped = computer.processor
  let mouse = computer.input.mouse
  let stack = cpu[esp] - 8
  computer.input.interrupted = some(cpu.readRegisters)
  computer.memory.write(stack, mouseReturned)
  computer.memory.write(stack + 4, uint32(codeSegment.selector))
  cpu[esp] = stack
  cpu[eax] = changes.toBits
  cpu[ebx] = mouse.buttons.toBits
  cpu[ecx] = uint32(mouse.x * scale)
  cpu[edx] = uint32(mouse.y)
  cpu[esi] = 0
  cpu[edi] = 0
  cpu[eip] = handler.address

proc deliverMouse*(computer: Computer) =
  ## Hand the oldest waiting mouse event to the program, if it can take one now.
  let changes = computer.input.takeMouse
  if computer.input.handler.isNone: return
  let handler = computer.input.handler.get
  if changes * handler.wanted != {}: computer.callHandler(handler, changes * handler.wanted)

proc finishMouse*(computer: Computer) =
  ## The program's handler returned: go on with what it interrupted.
  computer.processor.writeRegisters(computer.input.interrupted.get)
  computer.input.interrupted = none(Registers)

proc serveMouse*(computer: Computer) =
  ## Answer interrupt 33h.
  template cpu: untyped = computer.processor
  template mouse: untyped = computer.input.mouse
  case cpu[ax]
  of 0x0: # is there a mouse?
    cpu[ax] = 0xFFFF
    cpu[bx] = 2
  of 0x3: # where is it?
    computer.ask
    cpu[bx] = mouse.buttons.toBits
    cpu[cx] = uint32(mouse.x)
    cpu[dx] = uint32(mouse.y)
  of 0x4: # put it somewhere
    mouse.x = int(cpu[cx])
    mouse.y = int(cpu[dx])
  of 0x7, 0x8, 0xF: discard # ranges and speed: the window has its own
  of 0xC: computer.input.handler = some(MouseHandler(address: cpu[edx], wanted: cpu[cx].toChanges))
  else: computer.miss("mouse service " & cpu[ax].toHex(4))

# --- BIOS ---
# The BIOS services the program asks for: video, keyboard and printer.

const
  vesaSuccess = 0x4F
  textMode = 0x5003
  noPrinter = 0x29 ## out of paper, and no answer in time
  paletteIndexPort = 0x3C8
  palettePort = 0x3C9
  statusPort = 0x3DA
  (diAt, axAt, esAt) = (0x0'u32, 0x1C'u32, 0x22'u32)
    ## Where these registers are in memory, when the program asks for a service in real mode.

proc serveVideo*(computer: Computer) =
  ## Answer interrupt 10h.
  template cpu: untyped = computer.processor
  case cpu[ah]
  of 0x00: discard # choose an old mode; the picture stays as it is
  of 0x0F: cpu[ax] = textMode
  of 0x4F:
    case cpu[al]
    of 0x02: discard # choose a mode; there is only one
    of 0x05: # show a bank, or say which it is
      if cpu[bh] == 0: computer.card.showBank(computer.memory, int(cpu[edx]))
    else: computer.miss("video service " & cpu[ax].toHex(4))
    cpu[ax] = vesaSuccess
  else: computer.miss("video service " & cpu[ax].toHex(4))

proc describeVideo*(computer: Computer; registers: Address): bool =
  ## Answer the questions about graphics modes, which the program asks in real mode with its
  ## registers in memory at `registers`. False if it is another question.
  let segment = computer.memory.read(registers + esAt, uint16)
  let answer = 16 * segment.uint32 + computer.memory.read(registers + diAt, uint16)
  proc writeWords(address: Address; words: varargs[uint16]) =
    for i, word in words: computer.memory.write(address + 2 * uint32(i), word)
  case computer.memory.read(registers + axAt, uint16)
  of 0x4F00:
    computer.memory.writeBytes(answer, "VESA")
    writeWords(answer + 4, 0x102)
  of 0x4F01:
    # attributes, window, granularity 64, size 64, segment, -, function (2), row, size, format
    writeWords(answer, 0x1B, 7, 64, 64, uint16(videoWindow div 16), 0, 0, 0, pictureWidth,
               pictureWidth, pictureHeight, 0x1008, 0x0801, 1)
  else: return false
  computer.memory.write(registers + axAt, uint16(vesaSuccess))
  true

proc writePort*(computer: Computer; port: uint32; size: int; value: uint32) =
  ## The program sets colors through two ports.
  for i in 0 ..< size:
    let part = uint8((value shr (8 * i)) and 0xFF)
    case port + uint32(i)
    of paletteIndexPort: computer.card.choosePaletteEntry(part)
    of palettePort: computer.card.addPaletteLevel(part)
    else: discard

proc readPort*(computer: Computer; port: uint32): uint32 =
  ## What a port says.
  if port == statusPort: computer.card.readStatus else: 0

proc serveKeyboard*(computer: Computer) =
  ## Answer interrupt 16h.
  template cpu: untyped = computer.processor
  case cpu[ah]
  of 0x00, 0x10:
    let key = computer.input.takeKey
    if key.isSome: cpu[ax] = key.get
    else: computer.stop(failed, "the program waits for a key that nobody can press")
  of 0x01, 0x11:
    computer.ask
    let key = computer.input.nextKey
    cpu.setFlag(zero, key.isNone)
    if key.isSome: cpu[ax] = key.get
    computer.deliverMouse
  else: cpu[ax] = 0

proc servePrinter*(computer: Computer) =
  ## Answer interrupt 17h: there is no printer. The program looks for one at three places.
  computer.processor[ax] = noPrinter shl 8

# --- DOS ---
# The DOS services the program asks for with interrupt 21h.

type DosError = enum
  notFound = 2, badHandle = 6, outOfMemory = 8, noMoreFiles = 18

const
  firstHandle = 5
  plainFile = 0
  ordinaryFile = 0x20 ## the attributes of a file that is neither hidden nor a folder
  screenDevice = 0x80D3
  dosExtender = 0x4734FFFF ## how DOS/4GW says that it is there

template cpu(computer: Computer): untyped = computer.processor

proc fail(computer: Computer; error: DosError) =
  ## Tell the program that its request failed, and why.
  computer.cpu.setFlag(carry, true)
  computer.cpu[ax] = uint32(error)

proc currentFile(computer: Computer): Option[DiskFile] =
  ## The open file that the program means.
  let handle = uint16(computer.cpu[bx])
  if handle in computer.openFiles: some(computer.openFiles[handle]) else: none(DiskFile)

proc currentName(computer: Computer): string =
  ## The name that the program gives.
  computer.memory.readText(computer.cpu[edx])

func freeHandle(computer: Computer): uint16 =
  ## The lowest handle that no open file has. The program's C library only knows small ones, and
  ## loses long writes to any other without a word.
  result = firstHandle
  while result in computer.openFiles: inc result

proc openFile(computer: Computer; mode: OpenMode) =
  let name = computer.currentName
  let file = computer.disk.open(name, mode)
  computer.log(mode, name, if file.isSome: "" else: "missing")
  if file.isNone: computer.fail(notFound)
  else:
    let handle = computer.freeHandle
    computer.openFiles[handle] = file.get
    computer.cpu[eax] = handle

proc closeFile(computer: Computer) =
  let file = computer.currentFile
  if file.isSome:
    file.get.close
    computer.openFiles.del uint16(computer.cpu[bx])

proc readFile(computer: Computer) =
  let file = computer.currentFile
  let data = if file.isSome: file.get.read(int(computer.cpu[ecx])) else: ""
  computer.memory.writeBytes(computer.cpu[edx], data)
  computer.cpu[eax] = uint32(data.len)

proc writeFile(computer: Computer) =
  ## Writing nothing at all means that the file ends here.
  let file = computer.currentFile
  let size = computer.cpu[ecx]
  let data = computer.memory.readBytes(computer.cpu[edx], int(size))
  if file.isNone or file.get.isConsole: computer.log("console:", data)
  elif size == 0: file.get.cut
  else: file.get.write(data)
  computer.cpu[eax] = size

proc moveInFile(computer: Computer) =
  let file = computer.currentFile
  if file.isNone:
    computer.fail(badHandle)
    return
  let distance = cast[int32]((computer.cpu[cx] shl 16) or computer.cpu[dx])
  let position = uint32(file.get.seek(distance, computer.cpu[al].meaning(FileOrigin)))
  computer.cpu[ax] = position and 0xFFFF
  computer.cpu[dx] = position shr 16

proc deleteFile(computer: Computer) =
  computer.log("delete", computer.currentName)
  if not computer.disk.delete(computer.currentName): computer.fail(notFound)

proc readAttributes(computer: Computer) =
  if computer.disk.findPath(computer.currentName).isSome: computer.cpu[cx] = ordinaryFile
  else: computer.fail(notFound)

proc findFirst(computer: Computer) =
  ## Look for a file by its exact name.
  const
    (attributesAt, sizeAt, nameAt) = (0x15'u32, 0x1A'u32, 0x1E'u32) ## in what DOS answers
    longestName = 12
  let path = computer.disk.findPath(computer.currentName)
  if path.isNone:
    computer.fail(noMoreFiles)
    return
  let answer = computer.searchResult
  let name = path.get.extractFilename.toUpperAscii
  computer.memory.writeBytes(answer + attributesAt,
                             char(ordinaryFile) & "\0\0\x21\x2A") # with a time and a date
  computer.memory.write(answer + sizeAt, uint32(getFileSize(path.get)))
  computer.memory.writeBytes(answer + nameAt, name[0 ..< min(name.len, longestName)] & "\0")

proc readDate(computer: Computer) =
  let date = computer.clock.date
  computer.cpu[cx] = uint32(date.year)
  computer.cpu[dh] = uint32(ord(date.month))
  computer.cpu[dl] = uint32(date.monthday)
  computer.cpu[ax] = uint32((ord(date.weekday) + 1) mod 7) # DOS starts the week on Sunday

proc readTime(computer: Computer) =
  computer.look
  if computer.onTime != nil: computer.onTime(computer)
  let date = computer.clock.date
  computer.cpu[ch] = uint32(date.hour)
  computer.cpu[cl] = uint32(date.minute)
  computer.cpu[dh] = uint32(date.second)
  computer.cpu[dl] = uint32(date.nanosecond div 10_000_000)

proc readFreeSpace(computer: Computer) =
  ## Plenty of room on the disk.
  computer.cpu[ax] = 64 # sectors in a cluster
  computer.cpu[bx] = 0x7FFF # clusters that are free
  computer.cpu[cx] = 512 # bytes in a sector
  computer.cpu[dx] = 0xFFFF # clusters in all

proc allocateParagraphs(computer: Computer) =
  let address = computer.memory.allocate(computer.cpu[ebx] * 16)
  if address.isSome: computer.cpu[eax] = address.get else: computer.fail(outOfMemory)

proc checkKey(computer: Computer) =
  computer.ask
  computer.cpu[al] = if computer.input.nextKey.isSome: 0xFF else: 0
  computer.deliverMouse

proc readKey(computer: Computer) =
  let character = computer.input.takeCharacter
  if character.isSome: computer.cpu[al] = character.get
  else: computer.stop(failed, "the program waits for a key that nobody can press")

proc serveDos*(computer: Computer) =
  ## Answer interrupt 21h.
  computer.cpu.setFlag(carry, false)
  case computer.cpu[ah]
  of 0x07, 0x08: computer.readKey
  of 0x0B: computer.checkKey
  of 0x19: computer.cpu[ax] = 2 # the program is on drive C
  of 0x1A: computer.searchResult = computer.cpu[edx]
  of 0x2A: computer.readDate
  of 0x2C: computer.readTime
  of 0x30: computer.cpu[eax] = 7 # DOS 7
  of 0x35: computer.cpu[ebx] = 0 # no interrupt has a handler worth keeping
  of 0x36: computer.readFreeSpace
  of 0x3C: computer.openFile(creating)
  of 0x3D: computer.openFile(if (computer.cpu[al] and 3) == 0: OpenMode.reading else: changing)
  of 0x3E: computer.closeFile
  of 0x3F: computer.readFile
  of 0x40: computer.writeFile
  of 0x41: computer.deleteFile
  of 0x42: computer.moveInFile
  of 0x43: computer.readAttributes
  of 0x44: computer.cpu[dx] = if computer.currentFile.isSome: plainFile else: screenDevice
  of 0x47: computer.memory.write(computer.cpu[esi], 0'u8) # in the drive's top folder
  of 0x48: computer.allocateParagraphs
  of 0x4C: computer.stop(exited, $computer.cpu[al])
  of 0x4E: computer.findFirst
  of 0x4F: computer.fail(noMoreFiles) # there is never a second file of the same name
  of 0xFF: computer.cpu[eax] = dosExtender
  of 0x0E, 0x25, 0x3B, 0x49, 0x4A, 0x57, 0x58: discard # nothing has to be done for these
  else: computer.miss("DOS service " & computer.cpu[ax].toHex(4))

# --- Extender ---
# The memory services of the DOS extender, interrupt 31h (DPMI).

const unknown = 0xFFFFFFFF'u32

proc readSegmentBase(computer: Computer) =
  ## Where the segment in `bx` starts.
  var base = 0'u32
  for segment in [prefixSegment, environmentSegment]:
    if segment.selector == computer.cpu[bx]: base = segment.base
  computer.cpu[cx] = base shr 16
  computer.cpu[dx] = base and 0xFFFF

proc allocateLow(computer: Computer) =
  ## Memory in the first megabyte.
  let address = computer.dosMemoryTop
  computer.dosMemoryTop += 16 * computer.cpu[bx]
  computer.cpu[ax] = address div 16
  computer.cpu[dx] = dataSegment.selector

proc callRealMode(computer: Computer) =
  ## An interrupt in real mode. The program only asks the video BIOS about its modes.
  let interrupt = computer.cpu[bl]
  if interrupt != 0x10 or not computer.describeVideo(computer.cpu[edi]):
    computer.miss("real mode interrupt " & interrupt.toHex(2))

proc readVersion(computer: Computer) =
  ## DPMI 0.90 on a 486.
  computer.cpu[ax] = 0x5A
  computer.cpu[bx] = 1
  computer.cpu[ecx] = 4

proc readFreeMemory(computer: Computer) =
  ## How much memory is left, in bytes and in pages; the rest is unknown.
  let answer = computer.cpu[edi]
  let free = memorySize - computer.memory.heapTop
  for i in 0'u32 .. 11:
    computer.memory.write(answer + 4 * i, if i == 0: free elif i <= 6: free div pageSize
                                          else: unknown)

proc allocateHigh(computer: Computer) =
  ## Memory above the first megabyte.
  let address = computer.memory.allocate((computer.cpu[bx] shl 16) or computer.cpu[cx])
  if address.isNone:
    computer.cpu.setFlag(carry, true)
    return
  let upper = address.get shr 16
  let lower = address.get and 0xFFFF
  computer.cpu[bx] = upper
  computer.cpu[cx] = lower
  computer.cpu[si] = upper # its handle, for giving it back
  computer.cpu[di] = lower

proc serveExtender*(computer: Computer) =
  ## Answer interrupt 31h.
  computer.cpu.setFlag(carry, false)
  case computer.cpu[ax]
  of 0x0006: computer.readSegmentBase
  of 0x0100: computer.allocateLow
  of 0x0300: computer.callRealMode
  of 0x0400: computer.readVersion
  of 0x0500: computer.readFreeMemory
  of 0x0501: computer.allocateHigh
  of 0x0101, 0x0502, 0x0600, 0x0601: discard # freeing and locking memory
  else:
    computer.miss("extender service " & computer.cpu[ax].toHex(4))
    computer.cpu.setFlag(carry, true)
