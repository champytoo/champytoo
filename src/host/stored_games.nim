## A saved game as the original keeps it: nine files, which hold parts of its memory, and four with
## the past of everybody, of which it only looks at one item at a time.
##
## Texts are saved with the records that have them, because they are elsewhere the next time.

import std/[options, sugar, tables]
import ../io/bytes
import ../mode/game_shelf
import ../sim/[calendar, new_managers]
import guest_memory, layout, live_competitions, live_fixtures, live_game, live_names

type
  DamagedGameError* = object of CatchableError
    ## The files are not as the original writes them.
  GameVersion* = enum
    ## Of the original, as it names itself.
    version281 = "2.81", version293 = "2.93"
  SaveFormat* = object
    ## Which program has saved a game. All four have files of their own form.
    program*: OriginalProgram
    version*: GameVersion
  HistoryFile* = enum
    matchFacts = "mchfax", clubHistories = "clhist", playerHistories = "plhist"
    managerHistories = "mghist"
  Histories* = array[HistoryFile, string] ## what is in each
  FileReader* = proc (file: string): string {.gcsafe.}
    ## Gives the contents of a file of a saved game, by its name without the slot and the ending.
  FileWriter* = proc (file, contents: string) {.gcsafe.}
  StoredPart = object
    ## So many bytes from an address, or a table of records.
    start: Address
    size: int ## of the whole part, or of a record
    count: Address ## where the number of records is, for a table
    countSize: int ## how many bytes that number has: 0 if it is not a table
    most: int ## for how many records there is room
    texts: seq[int] ## where a record has the addresses of its texts, in the order of the file
    innerTexts: seq[int] ## where it has a text itself, which is saved once more in front of it
  StoredFile = tuple[name: string, parts: seq[StoredPart]]
  Names = Table[string, Address] ## where the text of each is in memory
  Reader = object
    data: string
    at: int

func bytes(start: Address; size: int): StoredPart =
  StoredPart(start: start.listed, size: size)

func records(table: RecordTable; most: int; texts: openArray[int];
             innerTexts: openArray[int] = []): StoredPart =
  StoredPart(start: table.start.listed, size: table.size, count: table.count.listed, countSize: 2,
             most: most, texts: @texts, innerTexts: @innerTexts)

const
  latest* = SaveFormat(program: sixteenMegabytes, version: version293)
    ## The form that is read here. See `older_games.nim` for the others.
  factsSizes: array[GameVersion, int] = [462, 471]
  dayAt = 3 ## in the first file that is read of a game, and then the month and the year
  firstYear = 1900
  factsFile* = "gndata" ## which every saved game has
  namesFile: StoredFile = ("nmdata", @[
    StoredPart(start: nameRecords, size: sizeof(NameRecord), count: nameCount, countSize: 4,
               most: mostNames, texts: @[0]),
    StoredPart(start: namePositions, size: mostNames * sizeof(uint32))])
  otherFiles: seq[StoredFile] = @[
    (factsFile, @[bytes(0xA44978, 1), bytes(0xA44971, 1), bytes(0xA44970, 1), bytes(0xA4496C, 1),
                  bytes(0xA4496E, 2), bytes(0xA44975, 2), bytes(0x8BC5D0, 0x1A0),
                  bytes(0xA3AF7A, 2), bytes(0xA4496B, 1), bytes(0xA44969, 1), bytes(0xA4496D, 1),
                  bytes(0xA448FB, 9), bytes(0xA3AF78, 2), bytes(0xA4496A, 1), bytes(0xA44973, 1),
                  bytes(0x8BC5C8, 8), bytes(0x97F690, 0x14), bytes(0xA44972, 1)]),
    ("fxdata", @[bytes(0x1F3AA0, 0x340), bytes(0xA3AF36, 2), bytes(0xA3AF2E, 2),
                 bytes(0x97F6A4, 0x7B69C), bytes(0x562C60, 0x5140)]),
    ("trdata", @[bytes(0xF9850, 84000), bytes(0xA3AF26, 2), bytes(0xA08168, 0x32D7A),
                 bytes(0xA3AF24, 2)]),
    ("awdata", @[bytes(0xA3BCD4, 0x61CB), bytes(0xA3B62C, 0x685), bytes(0x10E070, 0x900)]),
    ("cpdata", @[records(competitionTable, most = 50, texts = [0, 4, 8, 0xC], innerTexts = [0x10]),
                 bytes(0x152698, 0x20670)]),
    ("tmdata", @[records(clubTable, most = 2300, texts = [4, 0, 8, 0xC, 0x10, 0x14, 0x18]),
                 bytes(0x1E8EC0, 0x11F8), bytes(0xA433A8, 0x19)]),
    ("pldata", @[records(playerTable, most = 10000, texts = [0, 4])]),
    ("mgdata", @[records(managerTable, most = 400, texts = [0, 4]), bytes(0xA4495A, 1),
                 bytes(0x18BBC8, 0x11FB0)])]
  historySizes*: array[HistoryFile, tuple[items, size: int]] = [(7000, 0x887), (2300, 0x13DD),
    (10000, 0x2D0), (400, 0xA9EC)]
    ## About how many matches, clubs, players and managers each has something, and how many bytes

func nameIn*(file: string; slot: int; program = sixteenMegabytes): string =
  ## What a file of a slot is called.
  file & $slot & "." & $program

func nameIn*(file: HistoryFile; slot: int; program = sixteenMegabytes): string =
  ($file).nameIn(slot, program)

func item*(contents: string; file: HistoryFile; number: int): string =
  ## What a file with the past has about one match, club, player or manager.
  let size = historySizes[file].size
  if contents.len < (number + 1) * size: raise newException(DamagedGameError, $file & " is cut off")
  contents[number * size ..< (number + 1) * size]

func addText(data: var string; text: string) =
  ## A text after its length.
  var length = newString(sizeof(int16))
  length.write(0, int16(text.len))
  data.add length & text

proc toFile(memory: GuestMemory; parts: seq[StoredPart]): string =
  for part in parts:
    var start = part.start
    var count = 1
    if part.countSize > 0:
      count = int(memory.read(part.count, uint16)) # there are never more names than that
      result.add memory.readBytes(part.count, part.countSize)
    for _ in 1 .. count:
      for offset in part.texts:
        result.addText memory.readText(memory.read(start + Address(offset), Address))
      for offset in part.innerTexts: result.addText memory.readText(start + Address(offset))
      result.add memory.readBytes(start, part.size)
      start += Address(part.size)

func take(reader: var Reader; size: int): string =
  if size < 0 or size > reader.data.len - reader.at:
    raise newException(DamagedGameError, "a file is cut off")
  result = reader.data[reader.at ..< reader.at + size]
  reader.at += size

func takeText(reader: var Reader): string =
  reader.take(int(reader.take(sizeof(int16)).read(0, int16)))

func takeCount(reader: var Reader; part: StoredPart): string =
  ## The number of records in a table, as it is kept in memory.
  result = reader.take(part.countSize)
  let count = if part.countSize == sizeof(uint32): int(result.read(0, uint32))
              else: int(result.read(0, uint16))
  if count > part.most: raise newException(DamagedGameError, "there are too many records")

proc put(memory: GuestMemory; newTexts: seq[(Address, string)]) =
  ## Put texts into memory, and their addresses where they are asked for.
  var data = ""
  for (_, text) in newTexts: data.add text & "\0"
  if data.len == 0: return
  var place = memory.allocate(uint32(data.len)).get
  memory.writeBytes(place, data)
  for (asker, text) in newTexts:
    memory.write(asker, place)
    place += Address(text.len + 1)

proc restore(memory: GuestMemory; file: StoredFile; contents: string; names = Names()) =
  ## Put the parts of a file where they belong. Texts that are among the names are there already.
  var reader = Reader(data: contents)
  var newTexts: seq[(Address, string)]
  for part in file.parts:
    var start = part.start
    var count = 1
    if part.countSize > 0:
      memory.writeBytes(part.count, reader.takeCount(part))
      count = int(memory.read(part.count, uint16))
    for _ in 1 .. count:
      let texts = collect(for _ in part.texts: reader.takeText)
      for _ in part.innerTexts: discard reader.takeText
      memory.writeBytes(start, reader.take(part.size))
      for i, offset in part.texts:
        let asker = start + Address(offset)
        if texts[i] in names: memory.write(asker, names[texts[i]])
        else: newTexts.add (asker, texts[i])
      start += Address(part.size)
  if reader.at < reader.data.len: raise newException(DamagedGameError, "there is more in a file")
  memory.put(newTexts)

proc findFamous(memory: GuestMemory) =
  ## Note which competitions are the ones that the rules know.
  const englishCodeAt = 4'u32
  var codes: seq[string]
  for number in 0 ..< memory.count(competitionTable):
    let start = competitionTable.start.listed + Address(number * competitionTable.size)
    codes.add memory.readText(memory.read(start + englishCodeAt, Address))
  memory.findFamous(codes)

func findNames(memory: GuestMemory): Names =
  let count = int(memory.read(nameCount, uint32))
  let records = memory.view(nameRecords, count, NameRecord)
  for number in 0 ..< count:
    # In front of a name in the book is a space that whoever has it does not see.
    let place = records[number].text + 1
    result[memory.readText(place)] = place

func listStoredFiles*(): seq[string] =
  ## The files without those with the past, which are changed while the game goes on.
  for file in namesFile & otherFiles: result.add file.name

func findVersion*(facts: string): Option[GameVersion] =
  ## Which version has saved the file with the facts? Each knows a different number of them.
  for version, size in factsSizes:
    if facts.len == size: return some(version)

func readDate*(facts: string): Option[Date] =
  ## The day that is saved in the file with the facts, if it looks like one.
  if facts.len < dayAt + 3: return
  let date = Date(day: int(facts.read(dayAt, uint8)), month: int(facts.read(dayAt + 1, uint8)),
                  year: firstYear + int(facts.read(dayAt + 2, uint8)))
  if date.month in 1 .. 12 and date.day in 1 .. monthDays(date.year, date.month): some(date)
  else: none(Date)

proc store*(memory: GuestMemory; write: FileWriter) =
  ## Hand out what is to be written to each of these files.
  for file in namesFile & otherFiles: write(file.name, memory.toFile(file.parts))

proc restore*(memory: GuestMemory; read: FileReader) =
  ## Fill the memory with what is in them.
  memory.restore(namesFile, read(namesFile.name))
  let names = memory.findNames
  for file in otherFiles: memory.restore(file, read(file.name), names)
  if memory.count(humanTable) > mostHumans or not memory.hasRoomForFixtures:
    raise newException(DamagedGameError, "there is more than there is room for")
  memory.findFamous
