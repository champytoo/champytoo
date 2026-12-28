## Writing a database as `src/io/databases.nim` reads it.

import std/[sequtils, strutils]
import io/[bytes, texts]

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

func size(records: seq[seq[Field]]; column: int): int =
  ## How much room a field needs.
  case records[0][column].kind
  of numberField: digits
  of textField: max(1, records.mapIt(it[column].text.len).max)

func toBytes(field: Field; size: int): string =
  case field.kind
  of numberField: field.number.digitsOf(size)
  of textField: field.text.alignLeft(size, '\0')

func toDatabase*(records: seq[seq[Field]]): string =
  ## The contents of a file. All records have the same fields in the same order.
  let sizes = toSeq(0 .. records[0].high).mapIt(records.size(it))
  result = '\0'.repeat(sizeof(uint16))
  result.write 0, uint16(sizes.len)
  for column, field in records[0]:
    result.add char(field.name.len) & field.name & char(ord(field.kind)) & char(sizes[column]) &
      "\0\0"
  result.add records.len.digitsOf(countDigits) & skipped
  for record in records:
    for column, field in record:
      doAssert field.name == records[0][column].name
      result.add field.toBytes(sizes[column])
