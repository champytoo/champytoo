## A game that the original has saved: the nine files of a slot, read into what `sim/` knows, and
## written again.
##
## Each file is a row of parts, in the order of the original's own routines for saving. One
## description of them serves for reading and for writing. What nobody has named yet is kept as
## bytes, so writing a game that was read gives the same files.

import std/[options, tables]
import ../sim/games
import bytes, competition_layouts, layouts, records, slot_files

type
  SlotFile* = enum
    ## Named as the original names them.
    namesFile = "nmdata", generalFile = "gndata", fixturesFile = "fxdata",
    transfersFile = "trdata", awardsFile = "awdata", competitionsFile = "cpdata",
    clubsFile = "tmdata", playersFile = "pldata", managersFile = "mgdata"
  SlotContents* = array[SlotFile, string]
  NameKind* = enum
    ## In the order of the original's numbers.
    competitionName, clubName, nationName, firstName, secondName, commentaryText
  SavedName* = object
    ## A text that people, teams, competitions or the commentary have. Many share one.
    text*: string
    kind*: NameKind
    nation*: Option[ClubId] ## where it is from
    uses*: int
  RecordKind = enum
    nameRecord, playerRecord, clubRecord, managerRecord, humanRecord, competitionRecord
  ListingAddress = uint32
    ## Where the original keeps something whose meaning is not known.
  SavedGame* = object
    names*: seq[SavedName] ## in the order of the alphabet
    players*: List[PlayerId, Player]
    clubs*: List[ClubId, Club]
    managers*: List[ManagerId, Manager]
    humans*: List[HumanId, Human]
    competitions*: List[CompetitionId, Competition]
    clubsByName*: seq[ClubId]
    today*, lastTurn*: Option[Date]
    weekday*: Weekday
    season*: int ## the year it began in
    seasonsBegun*: int
    records: array[RecordKind, seq[SlotRecord]] ## all that is known of each item, and what is not
    general: string
    unnamed: Table[ListingAddress, string]

const
  firstYear = 1900
  mostHumans = 16 ## the original always saves so many
  generalSize = 0x1D7
  clubsByNameAt = 0x1E8EC0'u32
  clubsByNameSize = 0x11F8

func fileName*(file: SlotFile; slot: int): string =
  ## What the original calls a file of a slot.
  $file & $slot & ".s16"

func exchange(record: Record; name: var SavedName) =
  record.choice 0x4, name.kind
  record.link 0x5, name.nation
  record.number 0xB, int16, name.uses

func exchange(record: Record; game: var SavedGame) =
  ## The file about the game itself. At 1AD it also has which countries are played, from A448FB. The
  ## rest is not known; what is at 1 comes from A44971 in the original's memory, at 7 from A44976,
  ## 8 from 8BC5D0, 1A8 from A3AF7A, 1B6 from A3AF78, 1B8 from A4496A, 1B9 from A44973, 1BA from
  ## 8BC5C8, 1C2 from 97F690, and 1D6 from A44972.
  record.number 0x0, uint8, game.seasonsBegun
  var weekday = ord(game.weekday) + 1
  record.number 0x2, uint8, weekday
  game.weekday = Weekday(max(0, weekday - 1))
  record.date 0x3, game.today
  var season = game.season - firstYear
  record.number 0x6, uint8, season
  game.season = season + firstYear
  record.date 0x1AA, game.lastTurn

func exchange(words: var Words; name: var SavedName) =
  ## There is always a space in front.
  var spaced = " " & name.text
  words.text 0, spaced
  name.text = spaced.substr(1)

func exchange(words: var Words; person: var (Player | Manager)) =
  words.text 0, person.firstName
  words.text 1, person.secondName

func exchange(words: var Words; club: var Club) =
  words.text 0, club.longName
  words.text 1, club.shortName
  words.text 2, club.englishShortName
  words.text 3, club.englishLongName
  words.text 4, club.nationality
  words.text 5, club.town
  words.text 6, club.ground

func exchange(words: var Words; competition: var Competition) =
  ## The second is the code in English, the last names a picture.
  words.text 0, competition.code
  words.text 2, competition.shortName
  words.text 3, competition.name

func exchange(words: var Words; human: var Human) = discard

func keepParts(file: var SlotStream; game: var SavedGame; parts: varargs[(ListingAddress, int)]) =
  ## Parts that nobody has named yet, by address and size.
  for (address, size) in parts: file.part(size, game.unnamed.mgetOrPut(address))

func exchangeManagers(file: var SlotStream; game: var SavedGame) =
  file.list(int16, texts = 2, size = 0x27, game.managers.items, game.records[managerRecord])
  var count = game.humans.len
  file.number(uint8, count)
  game.humans.items.setLen(mostHumans)
  file.items(texts = 0, size = 0x11FB, game.humans.items, game.records[humanRecord])
  game.humans.items.setLen(count)

func exchangeClubsByName(file: var SlotStream; game: var SavedGame) =
  ## The numbers of all clubs, in room for more of them.
  const size = sizeof(int16)
  var numbers = game.unnamed.getOrDefault(clubsByNameAt)
  if not file.isReading:
    for i, club in game.clubsByName: numbers.write(size * i, int16(club))
  file.part(clubsByNameSize, numbers)
  if file.isReading:
    for i in 0 ..< game.clubs.len: game.clubsByName.add ClubId(numbers.read(size * i, int16))
  game.unnamed[clubsByNameAt] = numbers

func exchange(file: var SlotStream; kind: SlotFile; game: var SavedGame) =
  ## All parts of a file.
  template records: untyped = game.records
  case kind
  of namesFile:
    file.list(int32, texts = 1, size = 13, game.names, records[nameRecord])
    file.keepParts(game, (0x8C18D8'u32, 180000)) # where each name is, by its number
  of generalFile:
    if not file.isReading: game.general.writeFields(game)
    file.part(generalSize, game.general)
    if file.isReading: game.general.readFields(game)
  of fixturesFile:
    file.keepParts(game, (0x1F3AA0'u32, 0x340), (0xA3AF36'u32, 2), (0xA3AF2E'u32, 2),
                  (0x97F6A4'u32, 0x7B69C), (0x562C60'u32, 0x5140))
  of transfersFile:
    file.keepParts(game, (0xF9850'u32, 84000), (0xA3AF26'u32, 2), (0xA08168'u32, 0x32D7A),
                  (0xA3AF24'u32, 2))
  of awardsFile:
    file.keepParts(game, (0xA3BCD4'u32, 0x61CB), (0xA3B62C'u32, 0x685), (0x10E070'u32, 0x900))
  of competitionsFile:
    file.list(int16, texts = 5, size = 0x7D4, game.competitions.items, records[competitionRecord])
    file.keepParts(game, (0x152698'u32, 0x20670))
  of clubsFile:
    file.list(int16, texts = 7, size = 0x5BA, game.clubs.items, records[clubRecord])
    file.exchangeClubsByName(game)
    file.keepParts(game, (0xA433A8'u32, 0x19))
  of playersFile:
    file.list(int16, texts = 2, size = 0x168, game.players.items, records[playerRecord])
  of managersFile: file.exchangeManagers(game)

func readSavedGame*(contents: SlotContents): SavedGame =
  ## The game in the files of a slot. Raises if they are not whole.
  for kind, data in contents:
    var file = openForReading(data)
    file.exchange(kind, result)
    file.finish

func toFiles*(game: SavedGame): SlotContents =
  ## The files of a slot that holds this game.
  var fields = game
  for kind, data in result.mpairs:
    var file = openForWriting()
    file.exchange(kind, fields)
    data = file.data
