## The fields of the original's records, and what the numbers in them stand for.

import std/[options, typetraits]
import ../sim/[calendar, clubs, lists]
import bytes

export StoredError, firstYear

# --- Meanings ---
# What a number in a file stands for.

func meaning*[T: enum](number: SomeInteger; values: typedesc[T]): T =
  ## The value with this number. Raises a `StoredError` if there is none.
  let value = T.numbered(int(number))
  if value.isNone:
    raise newException(StoredError, "there is no " & name(T) & " with the number " & $number)
  value.get

# --- Records ---
# One description of a record serves for reading it and for writing it.
#
# Each routine moves one field between a record and a value, in the direction the record was opened
# for. When writing, a field that already means the value is left alone: so bytes with an unusual
# way to say the same stay as they were, as do those that no field names.

type Record* = object
  ## One record in memory.
  start: ptr UncheckedArray[byte]
  size: int
  isWriting: bool

const
  noLink = -1
  noShortLink = 255

func openRecord*(start: pointer; size: int; isWriting: bool): Record =
  ## The record of `size` bytes at `start`, for reading or for writing.
  Record(start: cast[ptr UncheckedArray[byte]](start), size: size, isWriting: isWriting)

func reading*(record: Record): Record =
  ## The same record, to look at what is in it now.
  Record(start: record.start, size: record.size, isWriting: false)

func place(record: Record; offset, size: int): pointer =
  if offset < 0 or offset + size > record.size:
    raise newException(IndexDefect, "no field at " & $offset & " of a record of " & $record.size)
  addr record.start[offset]

func load(record: Record; offset: int; T: typedesc[Number]): T =
  result = default(T)
  copyMem(addr result, record.place(offset, sizeof(T)), sizeof(T))

func store(record: Record; offset: int; value: Number) =
  copyMem(record.place(offset, sizeof(value)), addr value, sizeof(value))

template move(record: Record; value, stored, storing: untyped) =
  ## Read the value, or write it unless it is there already.
  if not record.isWriting: value = stored
  elif stored != value: storing

func isWriting*(record: Record): bool = record.isWriting
  ## Does it take the values, or give them?

func number*(record: Record; offset: int; T: typedesc[SomeInteger]; value: var int) =
  ## A whole number that is stored as a `T`.
  record.move(value, int(record.load(offset, T)), record.store(offset, T(value)))

func number*(record: Record; offset: int; value: var int8) =
  record.move(value, record.load(offset, int8), record.store(offset, value))

func overflowing*(record: Record; offset: int; value: var int) =
  ## A whole number of which the original keeps only what fits into 8 bits: 130 comes back as -126.
  record.move(value, int(record.load(offset, int8)), record.store(offset, cast[int8](value)))

func amount*(record: Record; offset: int; value: var float) =
  ## A number with a fraction, such as money.
  record.move(value, record.load(offset, float64), record.store(offset, float64(value)))

func flag*(record: Record; offset: int; value: var bool) =
  record.move(value, record.load(offset, uint8) != 0, record.store(offset, uint8(value)))

func member*[T: enum](record: Record; offset: int; item: T; items: var set[T]) =
  ## Whether one item is in a set, in a byte of its own.
  var isIn = item in items
  record.flag(offset, isIn)
  if isIn: items.incl item else: items.excl item

func mark*[T: enum](record: Record; offset, number: int; item: T; items: var set[T]) =
  ## Whether a byte has a number that puts an item into a set. Any other says something else, and is
  ## only changed if it has to.
  let isIn = record.load(offset, uint8) == uint8(number)
  if not record.isWriting:
    if isIn: items.incl item else: items.excl item
  elif isIn != (item in items): record.store(offset, if isIn: 1'u8 else: uint8(number))

func choice*[T: enum](record: Record; offset: int; value: var T) =
  ## One byte for one of several meanings, counted from 0.
  record.move(value, record.load(offset, uint8).meaning(T), record.store(offset, uint8(ord(value))))

func choice*[T: enum](record: Record; offset: int; value: var Option[T]) =
  ## The same, where the choice may not have been made yet.
  let number = if value.isSome: uint8(ord(value.get)) else: noShortLink
  let stored = record.load(offset, uint8)
  record.move(value, (if stored == noShortLink: none(T) else: some(stored.meaning(T))),
              record.store(offset, number))

func toLink[Id](number, none: int): Option[Id] =
  if number == none: options.none(Id) else: some(Id(number))

func link*[Id](record: Record; offset: int; value: var Option[Id]) =
  ## The number of another record, or none.
  let number = if value.isSome: int16(value.get) else: noLink
  record.move(value, toLink[Id](record.load(offset, int16), noLink), record.store(offset, number))

func link*[Id: AnyId](record: Record; offset: int; value: var Id) =
  ## The number of another record that is always there.
  record.move(value, Id(record.load(offset, int16)), record.store(offset, int16(value)))

func shortLink*[Id](record: Record; offset: int; value: var Option[Id]) =
  ## The same in one byte.
  let number = if value.isSome: uint8(value.get) else: noShortLink
  record.move(value, toLink[Id](int(record.load(offset, uint8)), noShortLink),
              record.store(offset, number))

func shortLink*[Id: AnyId](record: Record; offset: int; value: var Id) =
  ## The same for one that is always there.
  record.move(value, Id(record.load(offset, uint8)), record.store(offset, uint8(value)))

func pair*[T: range](record: Record; offset, shift: int; value: var T) =
  ## A number from 0 to 3 in two bits of a byte, `shift` bits up.
  let others = record.load(offset, uint8) and not (3'u8 shl shift)
  record.move(value, T((record.load(offset, uint8) shr shift) and 3),
              record.store(offset, others or (uint8(value) shl shift)))

func loadDate(record: Record; offset: int): Date =
  Date(day: int(record.load(offset, uint8)), month: int(record.load(offset + 1, uint8)),
       year: firstYear + int(record.load(offset + 2, uint8)))

func storeDate(record: Record; offset: int; date: Date) =
  for i, part in [date.day, date.month, date.year - firstYear]:
    record.store(offset + i, uint8(part))

func date*(record: Record; offset: int; value: var Date) =
  ## A date in three bytes.
  record.move(value, record.loadDate(offset), record.storeDate(offset, value))

func date*(record: Record; offset: int; value: var Option[Date]) =
  ## The same, where it can be missing: then the day is 0.
  let stored = record.loadDate(offset)
  record.move(value, (if stored.day == 0: none(Date) else: some(stored)),
              record.storeDate(offset, value.get(Date(year: firstYear))))

func season*(record: Record; offset: int; value: var int) =
  ## The year that a season began in, in two bytes. If there was none yet, they are 0.
  record.move(value, firstYear + int(record.load(offset, int16)),
              record.store(offset, int16(max(value, firstYear) - firstYear)))

func colors*(record: Record; offset: int; value: var Colors) =
  record.number offset, int16, value.text
  record.number offset + 2, int16, value.background

func dateOrMonth*(record: Record; offset: int; value: var Option[Date]) =
  ## A date of which only the month may be known: then the day is 0. If all of it is missing, the
  ## month is 0 too.
  let stored = record.loadDate(offset)
  record.move(value, (if stored.month == 0: none(Date) else: some(stored)),
              record.storeDate(offset, value.get(Date(year: firstYear))))

func readFields*[T](data: string; item: var T) =
  ## Fill in all that `exchange` finds for `item` in a record that is a string of bytes.
  mixin exchange
  if data.len > 0: openRecord(addr data[0], data.len, isWriting = false).exchange(item)

func writeFields*[T](data: var string; item: T) =
  ## Change such a record to say what `item` does. All other bytes stay as they are.
  mixin exchange
  var fields = item
  if data.len > 0: openRecord(addr data[0], data.len, isWriting = true).exchange(fields)
