## The game's databases, `.DB1` files: a header that names every field, and then the records.

import std/[options, sets, strutils, tables]
import bytes, texts

type
  Column = object
    start, size: int ## in each record
  Database* = object
    columns: Table[string, Column] ## by the name that the file gives a field
    emptyTexts, zeros: HashSet[string] ## fields without a column
    data: string
    start, recordSize: int ## of the records
    len*: int ## how many there are
    isOlder*: bool ## Is it from before 1997/98?

  DatabaseError* = object of CatchableError
    ## A file that is no database, or not a whole one, or that lacks a field. The text says why.

const
  countSize = 2
  skippedSize = 4 ## after the count, unless the file is older; the game skips it too
  columnEndSize = 4 ## after a name: whether it is a text, its size, and two bytes more
  digitValues = 128
  notSet = 0xFF ## the last digit, after zeros

func readNumber(data: string; start, size: int): Option[int] =
  ## A number in base 128, highest digit first; none if it is not set.
  var number = 0
  for at in start ..< start + size - 1: number = digitValues * number + ord(data[at])
  let last = ord(data[start + size - 1])
  if number == 0 and last == notSet: none(int) else: some(digitValues * number + last)

func readDatabase*(data: string): Database =
  ## The database in the contents of a file.
  ## Raises a `DatabaseError` if it is none, or if its end is missing.
  func ensureLength(length: int) =
    if data.len < length: raise newException(DatabaseError, "it is damaged, or no database")
  result = Database(data: data)
  var at = countSize
  ensureLength(at)
  for _ in 1 .. int(data.read(0, uint16)):
    ensureLength(at + 1)
    let length = int(data.read(at, uint8))
    ensureLength(at + 1 + length + columnEndSize + countSize)
    let name = data[at + 1 .. at + length]
    let size = int(data.read(at + length + 2, uint8))
    result.columns[name] = Column(start: result.recordSize, size: size)
    result.recordSize += size
    at += 1 + length + columnEndSize
  ensureLength(at + countSize)
  result.len = data.readNumber(at, countSize).get(0)
  result.start = at + countSize
  result.isOlder = data.len == result.start + result.len * result.recordSize
  if not result.isOlder: result.start += skippedSize
  ensureLength(result.start + result.len * result.recordSize)

func joinDatabases*(one, other: string): string =
  ## The contents of a file with the records of two older files that have the same fields.
  let (first, second) = (one.readDatabase, other.readDatabase)
  if not first.isOlder or not second.isOlder or first.columns != second.columns:
    raise newException(DatabaseError, "its two parts do not have the same fields")
  let count = first.len + second.len
  one[0 ..< first.start - countSize] & char(count div digitValues) & char(count mod digitValues) &
    one[first.start .. ^1] & other[second.start .. ^1]

func rename*(database: var Database; field, name: string) =
  ## Call a field something else, if the database has it and nothing else is called that.
  if field in database.columns and name notin database.columns:
    database.columns[name] = database.columns[field]

func supply*(database: var Database; field: string; isText: bool) =
  ## Say that no record has anything in a field that the database lacks.
  if field in database.columns: return
  if isText: database.emptyTexts.incl field else: database.zeros.incl field

func find(database: Database; row: int; field: string): Column =
  ## Where a field of a record is in the file.
  if row notin 0 ..< database.len: raise newException(IndexDefect, "no record " & $row)
  if field notin database.columns:
    raise newException(DatabaseError, "it has no field <" & field & ">")
  result = database.columns[field]
  result.start += database.start + row * database.recordSize

func text*(database: Database; row: int; field: string): string =
  ## A text field of one record. It is filled up to a fixed width.
  if field in database.emptyTexts: return ""
  let place = database.find(row, field)
  var last = place.start
  while last < place.start + place.size and database.data[last] != '\0': inc last
  database.data[place.start ..< last].strip(leading = false).decode

func number*(database: Database; row: int; field: string): Option[int] =
  ## A number field of one record, or none if it is not set.
  if field in database.zeros: return some(0)
  let place = database.find(row, field)
  database.data.readNumber(place.start, place.size)
