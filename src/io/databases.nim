## The game's databases, `.DB1` files, also those of the versions before 97/98: a header that names
## every field, and then the records.

import std/[math, options, sets, strutils, tables, unicode]
import bytes, texts
import ../sim/games except Table

# --- Words ---
# Some fields can only have one of these words. A formation or a region stands for its place in the
# list, a style for the number that `sim/clubs.nim` gives it, and a color for its place in the
# palette.

const
  formations* = ["VDEF", "532VD", "SWPVD", "442D", "451D", "CNTN", "532N", "352SW", "352N", "AJAX",
    "442N", "CMSN", "DIAN", "433N", "532A", "442A", "433VA", "424VA", "VATT"]
  styleWords* = {"CONT": passingStyle, "PASS": passingStyle, "DRCT": directStyle,
    "LONG": longBallStyle}
  colorWords* = {"BLA": 128, "WHI": 129, "DWHI": 130, "VLRED": 133, "LRED": 134, "RED": 135,
    "DRED": 136, "VDRED": 137, "VLORA": 138, "LORA": 139, "ORA": 140, "DORA": 141, "VDORA": 142,
    "VLYEL": 143, "LYEL": 144, "YEL": 145, "DYEL": 146, "VDYEL": 147, "VLGRN": 148, "LGRN": 149,
    "GRN": 150, "DGRN": 151, "DGRE": 151, "VDGRN": 152, "VLBLU": 153, "LBLU": 154, "BLU": 155,
    "DBLU": 156, "VDBLU": 157, "VLPUR": 158, "LPUR": 159, "PUR": 160, "DPUR": 180, "VDPUR": 162,
    "VLGRY": 163, "LGRY": 164, "GRY": 165, "DGRY": 166, "VDGRY": 167, "VLCYA": 168, "LCYA": 169,
    "CYA": 170, "DCYA": 171, "VDCYA": 172, "VLTRQ": 173, "LTRQ": 174, "TRQ": 175, "DTRQ": 176,
    "VDTRQ": 177, "VLWIN": 178, "LWIN": 179, "WIN": 180, "DWIN": 181, "VDWIN": 182, "LTUR": 174}
  continents*: array[Continent, string] = ["Africa", "Asia", "CONCACAF", "Europe", "Oceania",
    "South America", "Extinct"]
  regions* = ["Asia", "Balkan", "Brazil", "Great Britain", "Caribbean", "Central Africa",
    "Central America", "Eastern Europe", "France", "Germany", "Italy", "Low Countries",
    "Middle East", "North Africa", "North America", "Northern Europe", "Oceania", "Russia",
    "Scandinavia", "South Africa", "South America", "Southern Europe", "Spain"]

  foreignNames = staticRead("../../assets/foreign_names.txt")

func readForeignNames(list: string): Table[string, string] =
  result = initTable[string, string]()
  for line in list.splitLines:
    if line == "" or line.startsWith('#'): continue
    let parts = line.split(": ", maxsplit = 1)
    for name in parts[1].split(" | "): result[unicode.toLower(name)] = parts[0]

const englishNames = foreignNames.readForeignNames

func inEnglish*(name: string): string = englishNames.getOrDefault(unicode.toLower(name), name)
  ## The English name of a country or of a part of the world, which can be in French or Italian.

func findWord*(words: openArray[string]; text: string): int =
  ## Where a word is in a list, in small or large letters; -1 if it is not there.
  for place, word in words:
    if cmpIgnoreCase(word, text) == 0: return place
  -1

# --- Reading and changing ---

type
  Column = object
    start, size: int ## in each record
    isText: bool
  Database* = object
    columns: Table[string, Column] ## by the name that the file gives a field
    fields*: seq[string] ## the names in the order of the file
    emptyTexts, zeros: HashSet[string] ## fields without a column
    data: string
    start, recordSize: int ## of the records
    len*: int ## how many there are
    isOlder*: bool ## Is it from before 1997/98?

  DatabaseProblem* = enum
    noDatabase ## or not a whole one
    differentParts ## Two files that belong together do not have the same fields.
    lacksField
  DatabaseError* = object of CatchableError
    ## A file that cannot be used.
    problem*: DatabaseProblem
    field*: string ## that it lacks

const
  uniqueNumber* = "Unique ID" ## a field that tells the records apart, which nobody changes
  countSize = 2
  mostCounted = 32_767 ## the highest count that a file has room for
  skippedSize = 4 ## after the count, unless the file is older; the game skips it too
  columnEndSize = 4 ## after a name: whether it is a text, its size, and two bytes more
  digitValues = 128
  highestDigit = 255 ## The first digit of a number can be larger than the others.
  mostDigits = 8 ## of a number; those of the game have no more than four
  notSet = 0xFF ## the last digit, after zeros

func fail(problem: DatabaseProblem; field = "") {.noreturn.} =
  raise (ref DatabaseError)(msg: $problem & " " & field, problem: problem, field: field)

func readNumber(data: string; start, size: int): Option[int] =
  ## A number in base 128, highest digit first; none if it is not set.
  var number = 0
  for at in start ..< start + size - 1: number = digitValues * number + ord(data[at])
  let last = ord(data[start + size - 1])
  if number == 0 and last == notSet: none(int) else: some(digitValues * number + last)

func digitsOf(number: Option[int]; size: int): string =
  ## The same number as the file has it.
  result = repeat('\0', size)
  if number.isNone: result[^1] = char(notSet)
  else:
    var rest = number.get
    for at in countdown(size - 1, 1):
      result[at] = char(rest mod digitValues)
      rest = rest div digitValues
    result[0] = char(rest)

func countDigits(records: int): string =
  ## The count of a file. If there are more records, only its length tells how many there are.
  some(min(records, mostCounted)).digitsOf(countSize)

func placeRecords(database: var Database) =
  ## Find out where the records begin. If the count says that there are more than the file has,
  ## there are as many as it has, as long as none of them is cut off: the programs that others have
  ## changed databases with did not always count right.
  let (room, size) = (database.data.len - database.start, database.recordSize)
  database.isOlder = room == database.len * size
  if database.isOlder: return
  if room - skippedSize < database.len * size:
    if size == 0: fail noDatabase
    database.isOlder = (room - skippedSize) mod size != 0
    let whole = if database.isOlder: room else: room - skippedSize
    if whole <= 0 or whole mod size != 0: fail noDatabase
    database.len = whole div size
  if not database.isOlder: database.start += skippedSize

func readDatabase*(data: string): Database =
  ## The database in the contents of a file.
  ## Raises a `DatabaseError` if it is none, or if its end is missing.
  func ensureLength(length: int) =
    if data.len < length: fail noDatabase
  result = Database(data: data)
  var at = countSize
  ensureLength(at)
  for _ in 1 .. int(data.read(0, uint16)):
    ensureLength(at + 1)
    let length = int(data.read(at, uint8))
    ensureLength(at + 1 + length + columnEndSize + countSize)
    let name = data[at + 1 .. at + length]
    let isText = data[at + length + 1] != '\0'
    let size = int(data.read(at + length + 2, uint8))
    if size == 0 or (size > mostDigits and not isText): fail noDatabase
    result.columns[name] = Column(start: result.recordSize, size: size, isText: isText)
    result.fields.add name
    result.recordSize += size
    at += 1 + length + columnEndSize
  ensureLength(at + countSize)
  result.len = data.readNumber(at, countSize).get(0)
  result.start = at + countSize
  if result.len == mostCounted and result.recordSize > 0:
    result.len = max(result.len, (data.len - result.start) div result.recordSize)
  result.placeRecords

func joinDatabases*(one, other: string): string =
  ## The contents of a file with the records of two older files that have the same fields.
  let (first, second) = (one.readDatabase, other.readDatabase)
  if not first.isOlder or not second.isOlder or first.columns != second.columns:
    fail differentParts
  one[0 ..< first.start - countSize] & countDigits(first.len + second.len) &
    one[first.start .. ^1] & other[second.start .. ^1]

func rename*(database: var Database; field, name: string) =
  ## Call a field something else, if the database has it and nothing else is called that.
  if field in database.columns and name notin database.columns:
    database.columns[name] = database.columns[field]

func supply(database: var Database; field: string; isText: bool) =
  ## Say that no record has anything in a field that the database lacks.
  if field in database.columns: return
  if isText: database.emptyTexts.incl field else: database.zeros.incl field

func has*(database: Database; field: string): bool = field in database.columns

func find(database: Database; row: int; field: string): Column =
  ## Where a field of a record is in the file.
  if row notin 0 ..< database.len: raise newException(IndexDefect, "no record " & $row)
  if field notin database.columns: fail(lacksField, field)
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

func isText*(database: Database; field: string): bool = database.columns[field].isText

func mostLetters*(database: Database; field: string): int = database.columns[field].size - 1
  ## That a text field has room for. The original needs a zero behind them.

func mostNumber*(database: Database; field: string): int =
  ## That a number field has room for.
  let size = database.columns[field].size
  if size == 1: highestDigit - 1 else: (highestDigit + 1) * digitValues ^ (size - 1) - 1

func put(database: var Database; row: int; field, bytes: string) =
  let place = database.find(row, field)
  for at in 0 ..< place.size:
    database.data[place.start + at] = if at < bytes.len: bytes[at] else: '\0'

func write*(database: var Database; row: int; field, text: string) =
  ## Change a text field of one record. The text must not be longer than there is room for. Raises a
  ## `ValueError` if the game does not have all its letters.
  let bytes = text.encode
  doAssert bytes.len <= database.mostLetters(field)
  database.put(row, field, bytes)

func write*(database: var Database; row: int; field: string; number: Option[int]) =
  ## Change a number field of one record. Without a number it is not set.
  doAssert number.get(0) in 0 .. database.mostNumber(field)
  database.put(row, field, number.digitsOf(database.columns[field].size))

func count(database: var Database; records: int) =
  ## Note how many there are now.
  database.len = records
  let place = database.start - countSize - (if database.isOlder: 0 else: skippedSize)
  for at, digit in countDigits(records): database.data[place + at] = digit

func add*(database: var Database): int =
  ## Put a record with nothing in it behind the others, and return which one it is.
  var next = 0
  if uniqueNumber in database.columns:
    for row in 0 ..< database.len:
      next = max(next, database.number(row, uniqueNumber).get(0) + 1)
  result = database.len
  database.data.setLen(database.start + result * database.recordSize)
  database.data.add repeat('\0', database.recordSize)
  database.count(result + 1)
  if uniqueNumber in database.columns: database.write(result, uniqueNumber, some(next))

func delete*(database: var Database; rows: varargs[int]) =
  ## Take out some records.
  let gone = rows.toHashSet
  var data = database.data[0 ..< database.start]
  for row in 0 ..< database.len:
    let start = database.start + row * database.recordSize
    if row notin gone: data.add database.data[start ..< start + database.recordSize]
  database.data = data
  database.count(database.len - gone.len)

func contents*(database: Database): string = database.data
  ## All of the file.

# --- Those for 1995/96 and 1996/97 ---
# They say almost the same as those for 1997/98, but partly under other names, and the players are
# in two files. The versions for France, Italy and Spain have those who play there in a third one.

const
  olderPlayerFiles* = ["pldata1.db1", "pldata2.db1"] ## those in Britain, and those elsewhere
  thirdPlayerFile* = "pldata3.db1"
  otherNames = [("UK Long Name", "Long Name"), ("UK Short Name", "Short Name"),
    ("City or Area", "City"), ("Stadium Name", "Stadium"), ("Reputation", "Standard"),
    ("Home Text Col", "Home Col 1"), ("Home Back Col", "Home Col 2"),
    ("Away Text Col", "Away Col 1"), ("Away Back Col", "Away Col 2"),
    ("Last Division", "Last Div"), ("Last Position", "Last Pos"), # of teams
    ("Current Club", "Club"), ("Date of Birth", "Birth Date"), # of players
    ("Current Club", "M/Club"), ("National Job", "M/Int"), ("Date Joined", "Ap/Club"),
    ("Date Started", "Ap/Int"), ("Favoured Club", "Favoured"), ("Playing ?", "Playing"),
    ("Motivating Abil", "Ability"), ("Judgement", "Ability"), ("Yrs In Game", "Yrs in game"),
    ("Yrs In Game", "Seasons")] # of managers
    ## Each field that the files for 1997/98 have, and what it was called before.
  nationality = "UK description" ## of a country, such as "Swedish"; new in version 2.93
  lackingTexts = ["Date Joined", "Contract Ends"]
  lackingNumbers = ["Under 21", "B team ?", "Transfer Record", "Adaptability", "Board Conf.",
    "Reputation"] # of players, and only in 1995/96
    ## A number of 0 stands for one that nobody knows.

func findOlderYear*(players: Database): Option[int] =
  ## In which year the season began that an older file is for. The first one had no reputations.
  if not players.isOlder: none(int)
  elif players.has("Reputation"): some(1996)
  else: some(1995)

func nameInFile*(database: Database; field: string): string =
  ## What the file itself calls a field with this name of 1997/98.
  result = field
  if field in database.fields: return
  for (name, before) in otherNames:
    if name == field and before in database.fields: return before

func readAnyDatabase*(data: string): Database =
  ## The database in the contents of a file of either version, with the names for 1997/98.
  result = data.readDatabase
  result.supply(nationality, isText = true)
  if not result.isOlder: return
  for (name, before) in otherNames: result.rename(before, name)
  for name in lackingTexts: result.supply(name, isText = true)
  for name in lackingNumbers: result.supply(name, isText = false)
