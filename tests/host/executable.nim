## Load a DOS/4GW program (an LE file) into memory, and make it ready to run there.

import std/strutils
import processor
import io/bytes
import original_saves/original_memory

# --- Executable ---
# Copy the parts of the program to their places, and write the addresses in it that depend on these.

type
  Program* = object
    ## Where the parts of a loaded program are.
    base*, top*, codeEnd*, entry*, stack*: Address
  ExecutableError* = object of CatchableError

  Header = object
    data: string
    stub, start: int ## where the DOS stub and the LE header begin in the file
  HeaderField = enum
    ## Offsets of numbers in the LE header.
    pageCount = 0x14, codeObject = 0x18, entryOffset = 0x1C, stackObject = 0x20,
    stackOffset = 0x24, pageSizeField = 0x28, lastPageSize = 0x2C, objectTable = 0x40,
    objectCount = 0x44, pageTable = 0x68, relocationTable = 0x6C, pagesStart = 0x80
  ProgramObject = object
    ## One segment of the program, and the pages of the file that fill it.
    base, size: Address
    firstPage, pages: int
  RelocationKind = enum
    segmentSelector, absolute, relative
  Relocation = object
    kind: RelocationKind
    offset: int16
    objectNumber: int
    target: uint32

const
  stubSize = 0x40 ## of the header of a DOS program
  nextHeaderAt = 0x3C ## in it: where the header of what it starts is
  objectSize = 24 ## of an entry in the table of objects
  (baseAt, firstPageAt, pagesAt) = (4, 12, 16) ## in such an entry

  # What the two bytes that begin a relocation say.
  manyPlaces = 0x20'u8 ## A list of places follows, not a single one.
  otherTargets = 3'u8 ## The target is outside of the program.
  hasLongObject = 0x40'u8 ## The number of its object takes two bytes.
  hasLongTarget = 0x10'u8 ## The target takes four bytes.

func `[]`(header: Header; field: HeaderField): int =
  int(header.data.read(header.start + ord(field), uint32))

func findHeader(data: string): Header =
  ## The LE header, behind one or more DOS programs that only start the next.
  var stub = data.find("MZ")
  while stub >= 0:
    if stub + stubSize <= data.len:
      let start = stub + int(data.read(stub + nextHeaderAt, uint32))
      if data.continuesWith("LE\0\0", start): return Header(data: data, stub: stub, start: start)
    stub = data.find("MZ", stub + 1)
  raise newException(ExecutableError, "this is not a DOS/4GW program")

func readObjects(header: Header): seq[ProgramObject] =
  result = @[]
  for i in 0 ..< header[objectCount]:
    let at = header.start + header[objectTable] + objectSize * i
    result.add ProgramObject(size: header.data.read(at, uint32),
                             base: header.data.read(at + baseAt, uint32).listed,
                             firstPage: int(header.data.read(at + firstPageAt, uint32)) - 1,
                             pages: int(header.data.read(at + pagesAt, uint32)))

func toRelocationKind(code: uint8): RelocationKind =
  case code
  of 2: segmentSelector
  of 7: absolute
  of 8: relative
  else: raise newException(ExecutableError, "unknown kind of relocation: " & $code)

func readRelocation(data: string; at: var int): Relocation =
  ## The relocation at `at`, which moves on to the next one.
  let source = data.read(at, uint8)
  let flags = data.read(at + 1, uint8)
  if (source and manyPlaces) != 0 or (flags and otherTargets) != 0:
    raise newException(ExecutableError, "unknown relocation")
  result.kind = toRelocationKind(source and 0xF)
  result.offset = data.read(at + 2, int16)
  at += 4
  if (flags and hasLongObject) != 0:
    result.objectNumber = int(data.read(at, uint16))
    at += 2
  else:
    result.objectNumber = int(data.read(at, uint8))
    at += 1
  if result.kind != segmentSelector:
    if (flags and hasLongTarget) != 0:
      result.target = data.read(at, uint32)
      at += 4
    else:
      result.target = data.read(at, uint16)
      at += 2

func relocate(memory: OriginalMemory; objects: seq[ProgramObject]; page: Address;
              relocation: Relocation) =
  ## Write one address into the page at `page`.
  let site = cast[Address](cast[int32](page) + relocation.offset)
  let value = objects[relocation.objectNumber - 1].base + relocation.target
  case relocation.kind
  of segmentSelector: discard # the segments start at 0 here
  of absolute: memory.write(site, value)
  of relative: memory.write(site, value - site - 4)

func copyPages(header: Header; memory: OriginalMemory; part: ProgramObject) =
  for i in 0 ..< part.pages:
    let number = part.firstPage + i
    let size = if number == header[pageCount] - 1: header[lastPageSize] else: header[pageSizeField]
    let start = header.stub + header[pagesStart] + number * header[pageSizeField]
    memory.writeBytes(part.base + Address(i * header[pageSizeField]),
                      header.data[start ..< start + size])

func relocatePages(header: Header; memory: OriginalMemory; objects: seq[ProgramObject];
                   part: ProgramObject) =
  let table = header.start + header[relocationTable]
  for i in 0 ..< part.pages:
    let entry = header.start + header[pageTable] + 4 * (part.firstPage + i)
    var at = table + int(header.data.read(entry, uint32))
    let last = table + int(header.data.read(entry + 4, uint32))
    while at < last:
      memory.relocate(objects, part.base + Address(i * header[pageSizeField]),
                      header.data.readRelocation(at))

func load*(memory: OriginalMemory; data: string): Program =
  ## Copy the program in the file `data` into memory, ready to run.
  let header = findHeader(data)
  let objects = header.readObjects
  for part in objects: header.copyPages(memory, part)
  for part in objects: header.relocatePages(memory, objects, part)
  let code = objects[header[codeObject] - 1]
  result = Program(base: objects[0].base, codeEnd: code.base + code.size,
                   entry: code.base + Address(header[entryOffset]),
                   stack: objects[header[stackObject] - 1].base + Address(header[stackOffset]))
  for part in objects: result.top = max(result.top, part.base + part.size)

# --- Stack checks ---
# Leave out the check of the stack that begins many of the original's routines.
#
# The compiler put it there, to end the program with a message if it ran out of stack. It is about
# a tenth of the work on an ordinary day.

const
  checkStack = 0xBE238'u32.listed
  pushNumber = 0x68'u8 ## `push` with the size the routine needs, and then `call`
  call = 0xE8'u8
  callAt = 5'u32
  size = 10'u32 ## of the two instructions
  doNothing = "\x66\x2E\x0F\x1F\x84\0\0\0\0\0" ## one instruction of the same size

func checksStack(memory: OriginalMemory; address: Address): bool =
  ## Does the program push a number and call the check here?
  memory.read(address, uint8) == pushNumber and
    memory.read(address + callAt, uint8) == call and
    address + size + memory.read(address + callAt + 1, uint32) == checkStack

func removeStackChecks*(memory: OriginalMemory; program: Program) =
  ## Take every check out of the program's code. Do so before it runs.
  for address in program.base ..< program.codeEnd - size:
    if memory.checksStack(address): memory.writeBytes(address, doNothing)
