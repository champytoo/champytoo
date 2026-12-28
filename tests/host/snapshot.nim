## Save the computer to a file between two requests of the program, and go on from it later in a new
## one.
##
## A snapshot is a line of JSON, and after it the bytes that the line counts. It holds the
## original's memory: never commit one.

import std/[json, jsonutils, options, tables]
import original_saves/[guest_memory, layout]
import clock, computer, controls, disk, executable, graphics_card, input, processor

type
  OpenFile = object
    handle: uint16
    name: string
    mode: OpenMode
    position: int64
  Header = object
    version: int
    registers: seq[uint32] ## in the order of `savedRegisters`
    pageCounts: PageCounts
    clock: string
    input: Input
    heapTop, dosMemoryTop, searchResult: Address
    openFiles: seq[OpenFile]
    memoryParts: seq[tuple[address: Address, size: int]]
    cardSize: int
    writtenFiles: seq[tuple[name: string, size: int]]
  FileFilter* = proc (name: string): bool {.gcsafe.}
  SnapshotError* = object of CatchableError

const
  snapshotVersion* = 2 ## to be raised when older snapshots can no longer be restored
  savedRegisters = [eax, ebx, ecx, edx, esi, edi, ebp, esp, eip, eflags, ds, es, fs, gs, fpcw, fpsw,
                    fptag]

func usedMemory(computer: Computer; program: Program): seq[tuple[address: Address, size: int]] =
  ## The stretches of memory that are in use.
  @[(0'u32, int(lowSize)), (program.base, int(program.top - program.base)),
    (heapStart, int(computer.memory.heapTop - heapStart))]

proc describe(computer: Computer; program: Program): Header =
  ## All but the files that the program has written.
  result = Header(version: snapshotVersion, clock: $computer.clock, input: computer.input,
                  heapTop: computer.memory.heapTop, dosMemoryTop: computer.dosMemoryTop,
                  searchResult: computer.searchResult, cardSize: sizeof(CardContents),
                  memoryParts: computer.usedMemory(program))
  for register in savedRegisters: result.registers.add computer.processor[register]
  for handle, file in computer.openFiles:
    let mode = if file.mode == reading: reading else: changing # never empty it again
    result.openFiles.add OpenFile(handle: handle, name: file.name, mode: mode,
                                  position: file.position)
  result.pageCounts = computer.memory.readPageCounts
  if computer.restart.isSome: # the work of the port that begins again counts its page itself
    result.pageCounts = computer.restart.get.pageCounts
    for i, register in savedRegisters:
      let place = generalRegisters.find(register)
      if place >= 0: result.registers[i] = computer.restart.get.registers[place]

proc readAsBefore(computer: Computer; address: Address; size: int): string =
  ## A stretch of memory, as it was before the work of the port that has to begin again.
  result = computer.memory.readBytes(address, size)
  if computer.restart.isNone: return
  for (start, contents) in computer.restart.get.memory:
    if start < address or start + uint32(contents.len) > address + uint32(size): continue
    let offset = int(start - address)
    result[offset ..< offset + contents.len] = contents

proc saveSnapshot*(computer: Computer; program: Program; path: string;
                   isWanted: FileFilter = nil) =
  ## Save the computer to `path`, with the files the program has written: all, or the wanted ones.
  var header = computer.describe(program)
  var written: seq[string]
  for name in computer.disk.writtenFiles:
    if isWanted == nil or isWanted(name):
      written.add computer.disk.readWritten(name)
      header.writtenFiles.add (name, written[^1].len)
  let file = open(path, fmWrite)
  defer: file.close
  file.writeLine(header.toJson)
  for (address, size) in header.memoryParts:
    file.write(computer.readAsBefore(address, size))
  if file.writeBuffer(addr computer.card.contents, header.cardSize) != header.cardSize:
    raise newException(IOError, "the snapshot could not be written")
  for contents in written: file.write(contents)

proc readHeader(file: File): Header =
  result = Header()
  try:
    let header = file.readLine.parseJson
    if header["version"].getInt != snapshotVersion or
        header["cardSize"].getInt != sizeof(CardContents):
      raise newException(SnapshotError, "the snapshot has another version")
    result = header.jsonTo(Header)
  except EOFError, JsonParsingError, JsonKindError, KeyError, ValueError:
    raise newException(SnapshotError, "this is not a snapshot")

proc readExactly(file: File; size: int): string =
  result = newString(size)
  if size > 0 and file.readBuffer(addr result[0], size) != size:
    raise newException(SnapshotError, "the snapshot is not whole")

proc findWritten*(path: string; isWanted: FileFilter):
    Option[tuple[name, contents: string]] =
  ## The first wanted file among those the program had written, in the snapshot at `path`.
  let file = open(path)
  defer: file.close
  let header = file.readHeader
  var start = file.getFilePos + header.cardSize
  for (_, size) in header.memoryParts: start += size
  for (name, size) in header.writtenFiles:
    if isWanted(name):
      file.setFilePos(start)
      return some((name, file.readExactly(size)))
    start += size
  none(tuple[name, contents: string])

proc reopenFiles(computer: Computer; files: seq[OpenFile]) =
  ## Open the files that were open, each at its old place.
  computer.openFiles.clear
  for description in files:
    let file = computer.disk.open(description.name, description.mode)
    if file.isNone: raise newException(SnapshotError, description.name & " is gone")
    discard file.get.seek(description.position.int, fromStart)
    computer.openFiles[description.handle] = file.get

proc restoreSnapshot*(computer: Computer; path: string) =
  ## Make a new computer go on from the snapshot at `path`. Files in its folder for writing that are
  ## not in the snapshot stay as they are.
  let file = open(path)
  defer: file.close
  let header = file.readHeader
  for (address, size) in header.memoryParts:
    computer.memory.writeBytes(address, file.readExactly(size))
  let card = file.readExactly(header.cardSize)
  copyMem(addr computer.card.contents, addr card[0], card.len)
  for (name, size) in header.writtenFiles:
    computer.disk.replaceWritten(name, file.readExactly(size))
  for i, register in savedRegisters: computer.processor[register] = header.registers[i]
  computer.memory.writePageCounts(header.pageCounts)
  computer.reopenFiles(header.openFiles)
  computer.input = header.input
  computer.clock.continueFrom(header.clock)
  computer.memory.heapTop = header.heapTop
  computer.dosMemoryTop = header.dosMemoryTop
  computer.searchResult = header.searchResult
