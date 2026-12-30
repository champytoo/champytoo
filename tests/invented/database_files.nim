## Writing the three databases, as the original and `src/io/databases.nim` read them.

import std/[sequtils, strutils]
import io/[bytes, texts]

# --- Database layouts ---
# The fields of the three databases, in their order. ChampyToo finds a field by its name, but the
# original by its place.

const
  number* = '#' ## in front of the name of a field that is no text
  uniqueNumber* = "Unique ID" ## of a record; it is the place of the record in the file
  attributes* = [
    "#Adaptability", "#Aggression", "#Big-Occasion", "#Character", "#Consistency", "#Creativity",
    "#Determination", "#Dirtyness", "#Dribbling", "#Flair", "#Heading", "#Influence", "#Inj Prone",
    "#Marking", "#Off the ball", "#Pace", "#Passing", "#Positioning", "#Set Pieces", "#Shooting",
    "#Stamina", "#Strength", "#Tackling", "#Technique"]
  teamLayout* = @[
    "#Unique ID", "UK Long Name", "UK Short Name", "UK description", "Ita Long Name",
    "Ita Short Name", "Ita Description", "Ger Long Name", "Ger Short Name", "Ger Description",
    "Spa Long Name", "Spa Short Name", "Spa Description", "Fre Long Name", "Fre Short Name",
    "Fre Description", "Por Long Name", "Por Short Name", "Por Description", "Dut Long Name",
    "Dut Short Name", "Dut Description", "Nation", "Region", "#Developed", "#X Co-ord",
    "#Y Co-ord", "#EEC Member", "#TCoef 89-93", "City or Area", "Stadium Name", "#Capacity",
    "#Seating", "#Following", "#Reputation", "#Blend", "Formation", "Style", "Home Text Col",
    "Home Back Col", "Away Text Col", "Away Back Col", "Division", "Last Division",
    "#Last Position", "#Cash", "#League Std", "#Under 21", "#B team ?", "#Essential",
    "#Transfer Record", "#Italian Gender", "#French Gender", "#Portuguese Gend"]
  playerLayout* = @[
    "#Unique ID", "First Name", "Second Name", "Nation", "#Caps", "#Goals", "Current Club",
    "Date Joined", "Contract Ends", "Date of Birth", "#Age", "#Goalkeeper", "#Sweeper", "#Defence",
    "#Anchor", "#Midfield", "#Support", "#Attack", "#Right Sided", "#Left Sided", "#Central",
    "#Ability", "#Potential", "#Reputation"] & @attributes
  managerLayout* = @[
    "#Unique ID", "First Name", "Second Name", "Nation", "#Yrs In Game", "Favoured Club",
    "#Motivating Abil", "#Judgement", "#Reputation", "Formation", "Style", "Current Club",
    "Date Joined", "National Job", "Date Started", "#Playing ?", "#Board Conf."]

# --- Database file ---
# A header that names every field, and then the records.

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
  mostCounted = 32_767 ## If there are more records, the count stays at this.
  digitValues = 128
  highestDigit = 255 ## The first digit can be larger than the others.
  notSet = '\xFF' ## the last digit, after zeros
  skipped = "\0\0\0\0" ## between the count and the records, which nobody reads
  fieldEnd = "\0\0" ## of each field in the header; ChampyToo does not read it

func field*(name: string; number: int): Field = Field(name: name, kind: numberField, number: number)

func field*(name, text: string): Field = Field(name: name, kind: textField, text: text.encode)

func digitsOf(number, count: int): string =
  ## A number with the highest digit first.
  if number == notKnown: return '\0'.repeat(count - 1) & notSet
  result = ""
  var rest = number
  for _ in 2 .. count:
    result.insert($char(rest mod digitValues))
    rest = rest div digitValues
  doAssert rest <= highestDigit, "too large for a database: " & $number
  result.insert($char(rest))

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
      fieldEnd
  let written = records[part.a .. min(part.b, records.high)]
  result.add min(written.len, mostCounted).digitsOf(countDigits)
  if not isOlder: result.add skipped
  for record in written:
    for column, field in record: result.add field.toBytes(sizes[column])
