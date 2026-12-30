## Numbers as bytes, for all kinds of files: as wide as their type, or in as few bytes as they need.

# --- Numbers as wide as their type ---
# The lowest byte comes first. The files of the original have it like that, and so do all computers
# that ChampyToo runs on, so nothing has to be turned around.

type Number* = SomeInteger | SomeFloat

const firstYear* = 1900
  ## The original counts the years from here, in its files and in its memory.

func read*(data: string; offset: int; T: typedesc[Number]): T =
  ## The number of type `T` at `offset`.
  if offset < 0 or offset + sizeof(T) > data.len:
    raise newException(IndexDefect, "no number at offset " & $offset & " of " & $data.len)
  result = default(T)
  copyMem(addr result, addr data[offset], sizeof(T))

func write*(data: var string; offset: int; value: Number) =
  ## Store a number, as wide as its type.
  if offset < 0 or offset + sizeof(value) > data.len:
    raise newException(IndexDefect, "no number at offset " & $offset & " of " & $data.len)
  copyMem(addr data[offset], addr value, sizeof(value))

# --- One after the other ---
# Reading data from their beginning to their end, also numbers from 0 on in as few bytes as they
# need. If the data are damaged, that raises a `StoredError`.

type
  StoredError* = object of CatchableError
    ## The data are not what they should be.
  Cursor* = object
    ## How far data are read.
    data*: string
    at*: int
    needed*: int ## bytes of memory for what was read so far, if somebody counts them

const base = 128 ## Each byte has a part of the number, and this added if more follows.

func putCount*(data: var string; count: Natural) =
  ## The lowest part comes first.
  var rest = count
  while rest >= base:
    data.add char(rest mod base + base)
    rest = rest div base
  data.add char(rest)

type ByteWriter* = object
  ## Data that grow by one number after another.
  room: int ## for so many bytes from the start, so that they need not move as they grow
  data: string ## longer than what is used of it, as it takes time to make it longer
  used: int

const mostDigits = 10 ## bytes for a count

func newByteWriter*(room: int): ByteWriter = ByteWriter(room: room)

func len*(writer: ByteWriter): int = writer.used

func makeRoom(writer: var ByteWriter; count: int) =
  const more = 1000
  if writer.used + count <= writer.data.len: return
  if writer.data.len == 0: writer.data = newStringOfCap(writer.room)
  writer.data.setLen(writer.used + count + more)

func putCount*(writer: var ByteWriter; count: Natural) =
  writer.makeRoom(mostDigits)
  var rest = count
  while rest >= base:
    writer.data[writer.used] = char(rest mod base + base)
    inc writer.used
    rest = rest div base
  writer.data[writer.used] = char(rest)
  inc writer.used

func putNumber*(writer: var ByteWriter; value: Number) =
  ## As wide as its type.
  writer.makeRoom(sizeof(value))
  writer.data.write(writer.used, value)
  writer.used += sizeof(value)

func putBytes*(writer: var ByteWriter; bytes: string) =
  if bytes.len == 0: return
  writer.makeRoom(bytes.len)
  copyMem(addr writer.data[writer.used], addr bytes[0], bytes.len)
  writer.used += bytes.len

func takeData*(writer: var ByteWriter): string =
  ## All that was written. Then it is empty again. If that is little, the room stays for the next
  ## data.
  if 2 * writer.used < writer.data.capacity: result = writer.data[0 ..< writer.used]
  else:
    writer.data.setLen(writer.used)
    result = move writer.data
  writer.used = 0

func left*(cursor: Cursor): int = cursor.data.len - cursor.at
  ## How many bytes are not read yet.

func takeBytes*(cursor: var Cursor; count: Natural): string =
  if count > cursor.left: raise newException(StoredError, "the data end too soon")
  result = cursor.data[cursor.at ..< cursor.at + count]
  cursor.at += count

func takeNumber*[T: Number](cursor: var Cursor; kind: typedesc[T]): T =
  ## The next number, which is as wide as its type.
  if sizeof(T) > cursor.left: raise newException(StoredError, "the data end too soon")
  result = cursor.data.read(cursor.at, T)
  cursor.at += sizeof(T)

func takeCount*(cursor: var Cursor): int =
  var unit = 1
  while true:
    let part = int(cursor.takeNumber(uint8))
    if part mod base > (high(int) - result) div unit:
      raise newException(StoredError, "a number is too large")
    result += part mod base * unit
    if part < base: return
    if unit > high(int) div base: raise newException(StoredError, "a number does not end")
    unit *= base
