## Writing a database, as the original and `src/io/databases.nim` read it.

import std/[sequtils, strutils]
import io/[bytes, texts]
import database_layouts

type
  FieldKind = enum numberField, textField
  Field* = object
    ## A value of a record under the name that the file gives it.
    name: string
    case kind: FieldKind
    of numberField: number: int
    of textField: text: string

const
  notKnown* = -1 ## for a number that the database leaves open
  digits = 4 ## of every number
  countDigits = 2
  digitValues = 128
  notSet = '\xFF' ## the last digit, after zeros
  skipped = "\0\0\0\0" ## which nobody reads

func field*(name: string; number: int): Field = Field(name: name, kind: numberField, number: number)

func field*(name, text: string): Field = Field(name: name, kind: textField, text: text.encode)

func digitsOf(number, count: int): string =
  ## A number with the highest digit first.
  if number == notKnown: return '\0'.repeat(count - 1) & notSet
  result = ""
  var rest = number
  for _ in 1 .. count:
    result.insert($char(rest mod digitValues))
    rest = rest div digitValues
  doAssert rest == 0, "too large for a database: " & $number

func complete(record: seq[Field]; id: int; layout: seq[string]): seq[Field] =
  ## A record with all fields of a layout, in its order.
  result = @[]
  for entry in layout:
    let isNumber = entry[0] == number
    let name = if isNumber: entry[1 .. ^1] else: entry
    let given = record.filterIt(it.name == name)
    result.add(if name == uniqueNumber: field(name, id)
               elif given.len > 0: given[0]
               elif isNumber: field(name, 0)
               else: field(name, ""))
  for field in record: doAssert result.anyIt(it.name == field.name), "no such field: " & field.name

func size(records: seq[seq[Field]]; column: int): int =
  ## How much room a field needs. The original reads a text up to a zero.
  case records[0][column].kind
  of numberField: digits
  of textField: records.mapIt(it[column].text.len).max + 1

func toBytes(field: Field; size: int): string =
  case field.kind
  of numberField: field.number.digitsOf(size)
  of textField: field.text.alignLeft(size, '\0')

func toDatabase*(records: seq[seq[Field]]; layout: seq[string]; isOlder = false;
                 part = 0 .. int.high): string =
  ## The contents of a file, for 1997/98 or for the season before. It has only a part of the
  ## records, but room for all their texts.
  let records = toSeq(records.pairs).mapIt(it[1].complete(it[0], layout))
  let sizes = toSeq(0 .. layout.high).mapIt(records.size(it))
  result = '\0'.repeat(sizeof(uint16))
  result.write 0, uint16(sizes.len)
  for column, field in records[0]:
    result.add char(field.name.len) & field.name & char(ord(field.kind)) & char(sizes[column]) &
      "\0\0"
  let written = records[part.a .. min(part.b, records.high)]
  result.add written.len.digitsOf(countDigits)
  if not isOlder: result.add skipped
  for record in written:
    for column, field in record: result.add field.toBytes(sizes[column])
