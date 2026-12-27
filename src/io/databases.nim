## The game's databases, `.DB1` files: a header that names every field, and then the records.

import std/[options, strutils, tables]
import bytes, texts

type
  Column = object
    start, size: int ## in each record
  Database* = object
    columns: Table[string, Column] ## by the name that the file gives a field
    data: string
    start, recordSize: int ## of the records
    len*: int ## how many there are

const
  countSize = 2
  skippedSize = 4 ## after the count; the game skips it too
  columnEndSize = 4 ## after a name: whether it is a text, its size, and two bytes more
  digitValues = 128
  notSet = '\xFF' ## the last digit, after zeros

func toNumber(digits: string): Option[int] =
  ## A number in base 128, highest digit first; none if it is not set.
  if digits.strip(trailing = false, chars = {'\0'}) == $notSet: return none(int)
  var number = 0
  for digit in digits: number = digitValues * number + ord(digit)
  some(number)

func readDatabase*(data: string): Database =
  ## The database in the contents of a file.
  result.data = data
  var at = countSize
  for _ in 1 .. int(data.read(0, uint16)):
    let length = int(data.read(at, uint8))
    let name = data[at + 1 .. at + length]
    let size = int(data.read(at + length + 2, uint8))
    result.columns[name] = Column(start: result.recordSize, size: size)
    result.recordSize += size
    at += 1 + length + columnEndSize
  result.len = data[at ..< at + countSize].toNumber.get
  result.start = at + countSize + skippedSize

func readField(database: Database; row: int; name: string): string =
  if row notin 0 ..< database.len: raise newException(IndexDefect, "no record " & $row)
  let column = database.columns[name]
  let start = database.start + row * database.recordSize + column.start
  database.data[start ..< start + column.size]

func text*(database: Database; row: int; field: string): string =
  ## A text field of one record. It is filled up to a fixed width.
  database.readField(row, field).split('\0')[0].strip(leading = false).decode

func number*(database: Database; row: int; field: string): Option[int] =
  ## A number field of one record, or none if it is not set.
  database.readField(row, field).toNumber
