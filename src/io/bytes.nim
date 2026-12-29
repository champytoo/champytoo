## Numbers as bytes: as DOS programs write them, and in as few bytes as they need.


# --- Bytes ---
# Little-endian numbers in a string of bytes, as DOS programs write them.

type Number* = SomeInteger | SomeFloat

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

# --- Counts ---
# Numbers from 0 on in as few bytes as they need, and reading them and other bytes one after the
# other.

type
  StoredError* = object of CatchableError
    ## The data are not what they should be.
  Cursor* = object
    ## How far data are read.
    data*: string
    at*: int

const base = 128 ## Each byte has a part of the number, and this added if more follows.

func putCount*(data: var string; count: Natural) =
  ## The lowest part comes first.
  var rest = count
  while rest >= base:
    data.add char(rest mod base + base)
    rest = rest div base
  data.add char(rest)

func left*(cursor: Cursor): int = cursor.data.len - cursor.at
  ## How many bytes are not read yet.

func takeBytes*(cursor: var Cursor; count: Natural): string =
  if count > cursor.left: raise newException(StoredError, "the data end too soon")
  result = cursor.data[cursor.at ..< cursor.at + count]
  cursor.at += count

func takeCount*(cursor: var Cursor): int =
  var unit = 1
  while true:
    if cursor.left == 0: raise newException(StoredError, "the data end too soon")
    let part = ord(cursor.data[cursor.at])
    inc cursor.at
    if part mod base > (high(int) - result) div unit:
      raise newException(StoredError, "a number is too large")
    result += part mod base * unit
    if part < base: return
    if unit > high(int) div base: raise newException(StoredError, "a number does not end")
    unit *= base
