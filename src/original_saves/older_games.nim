## Games that the other programs of the original have saved, in the form that version 2.93 for 16
## megabytes gives to its own.
##
## There are four kinds of saved games of 97/98, and those of its predecessor, for which
## `predecessor_games.nim` is there. The program for 8 megabytes has less room: for 30
## competitions instead of 50, half as many clubs, and fewer matches on a day. Version 2.81 has sums
## of money as whole numbers in four bytes. It also lacks what version 2.93 knows since then: see
## `original_folder.nim`. Three fields more are not there, which nothing reads: they become 0.

import std/algorithm
import ../io/[bytes, season_layouts]
import predecessor_games, stored_games

type
  Room = object
    ## How much each program can keep.
    competitions, clubs, transfers, names: int
    tables: int ## of leagues and groups
    sheets: int ## for the matches of a day
    matches: int ## on a sheet
  ChangeKind = enum
    missing ## It is not there, and becomes 0.
    money ## It is a whole number in four bytes.
  Change = object
    ## How a part of a record differs from what version 2.93 for 16 megabytes has there.
    kind: ChangeKind
    at, size: int ## in the record of that

const
  moneySize = 8
  narrowMoney = 4
  rooms: array[LaterVersion, array[LaterProgram, Room]] = [
    [Room(competitions: 50, clubs: 2300, transfers: 4000, names: 40000, tables: 80, sheets: 250,
          matches: 120),
     Room(competitions: 30, clubs: 1150, transfers: 2000, names: 14000, tables: 75, sheets: 200,
          matches: 75)],
    [Room(competitions: 50, clubs: 2300, transfers: 4000, names: 45000, tables: 80, sheets: 300,
          matches: 120),
     Room(competitions: 30, clubs: 1150, transfers: 2000, names: 16000, tables: 75, sheets: 220,
          matches: 75)]]
  most = rooms[latest.version][latest.program]

func room(format: SaveFormat): Room = rooms[format.version][format.program]

func isOld(format: SaveFormat): bool = format.version == version281

func lacks(at, size: int): Change = Change(kind: missing, at: at, size: size)

func lacksItems(at, count, most, size: int): Change =
  ## A list with fewer items than there is room for in version 2.93 for 16 megabytes.
  lacks(at + count * size, (most - count) * size)

func sums(places: varargs[int]): seq[Change] =
  result = @[]
  for place in places: result.add Change(kind: money, at: place, size: moneySize)

func moved(changes: seq[Change]; distance: int): seq[Change] =
  ## The same for a record that is a part of another.
  result = @[]
  for change in changes:
    result.add Change(kind: change.kind, at: change.at + distance, size: change.size)

func changesOfSums(format: SaveFormat; places: varargs[int]): seq[Change] =
  ## Those of a record that has nothing but sums of money that can differ.
  if format.isOld: sums(places) else: @[]

func changesOfSeason(format: SaveFormat): seq[Change] =
  ## What a club has to show for a season.
  const (cupsAt, cupSize, purchaseFeeAt, saleFeeAt) = (0xE, 3, 0x130, 0x149)
  result.add lacksItems(cupsAt, format.room.competitions, most.competitions, cupSize)
  result.add format.changesOfSums(purchaseFeeAt, saleFeeAt)

func changesOfClub(format: SaveFormat): seq[Change] =
  const
    (nationalityAt, cashAt, wageLimitAt, unusedAt) = (0x10, 0x57, 0x5F, 0x6A)
    (placesAt, accountsAt, accountCount) = (0xA6, 0x1D3, 40)
  result.add lacksItems(placesAt, format.room.competitions, most.competitions, size = 1)
  if format.isOld:
    result.add [lacks(nationalityAt, 4), lacks(wageLimitAt, moneySize), lacks(unusedAt, 1)]
    for account in 0 ..< accountCount: result.add sums(accountsAt + moneySize * account)
    result.add sums(cashAt)
  for start in [thisSeasonAt, allSeasonsAt]: result.add format.changesOfSeason.moved(start)

func changesOfPlayer(format: SaveFormat): seq[Change] =
  const (eligibilitiesAt, unusedAt) = (0x8D, 0x40)
  const (wageAt, offeredWageAt, askingPriceAt, refusedOfferAt) = (0x44, 0x5F, 0x7A, 0x82)
  result.add lacksItems(eligibilitiesAt, format.room.competitions, most.competitions, size = 1)
  if format.isOld:
    result.add lacks(unusedAt, 4) & sums(wageAt, offeredWageAt, askingPriceAt, refusedOfferAt)

func changesOfHuman(format: SaveFormat): seq[Change] =
  const answersAt = 2 ## of each club
  result.add lacksItems(answersAt, format.room.clubs, most.clubs, size = 2)

func changesOfDeal(format: SaveFormat): seq[Change] =
  const (bidsAt, bidSize, bidCount) = (0x7, 0xA5, 5)
  const (exchangesAt, exchangeSize, exchangeCount) = (0x10, 0x27, 3)
  if not format.isOld: return
  result = @[]
  for bid in 0 ..< bidCount:
    let start = bidsAt + bid * bidSize
    result.add sums(start + 0x6, start + 0x8A)
    for exchange in 0 ..< exchangeCount:
      let place = start + exchangesAt + exchange * exchangeSize
      result.add sums(place + 0x4, place + 0xC)

func sizeBefore(changes: seq[Change]; size: int): int =
  ## How many bytes a record has there that has `size` of them here.
  result = size
  for change in changes:
    result -= (if change.kind == missing: change.size else: moneySize - narrowMoney)

func widen(record: string; changes: seq[Change]): string =
  var place = 0
  for change in changes.sortedByIt(it.at):
    let count = change.at - result.len
    result.add record[place ..< place + count]
    place += count
    case change.kind
    of missing: result.add newString(change.size)
    of money:
      var sum = newString(moneySize)
      sum.write(0, float64(record.read(place, int32)))
      result.add sum
      place += narrowMoney
  result.add record[place .. ^1]

func takeRecords(source: var Cursor; count, size: int; changes: seq[Change] = @[]): string =
  ## So many records one after the other. `size` is the one that they get.
  let sizeBefore = changes.sizeBefore(size)
  result = ""
  for _ in 1 .. count: result.add source.takeBytes(sizeBefore).widen(changes)

func takeAll(source: var Cursor; size: int; changes: seq[Change]): string =
  ## The same up to the end.
  source.takeRecords(source.left div changes.sizeBefore(size), size, changes)

func takeList(source: var Cursor; count, most, size: int; changes: seq[Change] = @[]): string =
  ## The same for a list that gets room for more.
  source.takeRecords(count, size, changes) & newString((most - count) * size)

func takeText(source: var Cursor): string =
  ## With its length in front of it.
  result = source.takeBytes(sizeof(int16))
  result.add source.takeBytes(int(result.read(0, uint16)))

func takeTable(source: var Cursor; texts, size: int; changes: seq[Change] = @[];
               missingText = -1): string =
  ## Records with their number in front of them, and each with so many texts in front of it.
  const noText = "\0\0"
  result = source.takeBytes(sizeof(uint16))
  for _ in 1 .. int(result.read(0, uint16)):
    for text in 0 ..< texts: result.add(if text == missingText: noText else: source.takeText)
    result.add source.takeRecords(1, size, changes)

func takeNames(source: var Cursor; format: SaveFormat): string =
  ## All names, and then where in the alphabet each is.
  const recordSize = 13
  result = source.takeBytes(sizeof(uint32))
  for _ in 1 .. int(result.read(0, uint32)):
    result.add source.takeText & source.takeBytes(recordSize)
  result.add source.takeList(format.room.names, most.names, sizeof(uint32))

func takeFacts(source: var Cursor; format: SaveFormat): string =
  const beforePrices = 441
  if not format.isOld: return source.takeBytes(source.left)
  var priceLevel = newString(moneySize)
  priceLevel.write(0, 1.0) # by which all prices are multiplied, in every game of version 2.93
  source.takeBytes(beforePrices) & "\0" & priceLevel & source.takeBytes(source.left)

func takeCalendar(source: var Cursor; format: SaveFormat): string =
  ## The days, their matches, and what each day is to each division.
  const (beforeSheets, matchSize, endOfSheet, days) = (0x344, 14, 5, 32 * 13)
  let room = format.room
  let sheet = @[lacksItems(0, room.matches, most.matches, matchSize)]
  result = source.takeBytes(beforeSheets)
  result.add source.takeList(room.sheets, most.sheets, most.matches * matchSize + endOfSheet, sheet)
  result.add source.takeRecords(days, most.competitions,
                                @[lacksItems(0, room.competitions, most.competitions, size = 1)])

func takeTransfers(source: var Cursor; format: SaveFormat): string =
  ## Those of the last twelve months, and the deals that go on. Behind each is their count.
  const (transferSize, feeAt, dealSize, dealCount) = (0x15, 0xB, 0x341, 250)
  result = source.takeList(format.room.transfers, most.transfers, transferSize,
                           format.changesOfSums(feeAt))
  result.add source.takeBytes(sizeof(uint16))
  result.add source.takeRecords(dealCount, dealSize, format.changesOfDeal)
  result.add source.takeBytes(sizeof(uint16))

func takeCompetitions(source: var Cursor; format: SaveFormat): string =
  const (competitionSize, tableSize) = (0x7D4, 0x67B)
  result = source.takeTable(texts = 5, competitionSize,
                            format.changesOfSums(0x20, 0x28, 0x30, 0x38))
  result.add source.takeList(format.room.tables, most.tables, tableSize)

func takeClubs(source: var Cursor; format: SaveFormat): string =
  ## Also their order by name, and the dearest transfer of the world.
  const (clubSize, dearestSize, feeAt, nationality) = (0x5BA, 0x19, 0xF, 4)
  result = source.takeTable(texts = 7, clubSize, format.changesOfClub,
                            missingText = if format.isOld: nationality else: -1)
  result.add source.takeList(format.room.clubs, most.clubs, sizeof(uint16))
  result.add source.takeRecords(1, dearestSize, format.changesOfSums(feeAt))

func takeManagers(source: var Cursor; format: SaveFormat): string =
  ## Also the people who play, and how many they are.
  const (managerSize, humanSize, humanCount) = (0x27, 0x11FB, 16)
  source.takeTable(texts = 2, managerSize) & source.takeBytes(1) &
    source.takeRecords(humanCount, humanSize, format.changesOfHuman)

func changesOfNote(format: SaveFormat): seq[Change] =
  ## A note in the career of a manager, with ten numbers.
  const (numbersAt, numberCount) = (7, 10)
  result = @[]
  for number in 0 ..< numberCount:
    result.add format.changesOfSums(numbersAt + moneySize * number)

func toLatest*(contents, file: string; format: SaveFormat): string =
  ## A file of a saved game as version 2.93 for 16 megabytes would have it. Raises an exception if
  ## it is damaged, unless `stored_games.nim` finds that out.
  const (playerSize, careerSeasonSize, feeAt, noteSize) = (0x168, 24, 5, 0x57)
  if format == latest: return contents
  if format.version in formerVersions: return contents.fromPredecessor(file, format.version)
  var source = Cursor(data: contents)
  result = case file
    of "nmdata": source.takeNames(format)
    of factsFile: source.takeFacts(format)
    of "fxdata": source.takeCalendar(format)
    of "trdata": source.takeTransfers(format)
    of "cpdata": source.takeCompetitions(format)
    of "tmdata": source.takeClubs(format)
    of "pldata": source.takeTable(texts = 2, playerSize, format.changesOfPlayer)
    of "mgdata": source.takeManagers(format)
    of $clubHistories: source.takeAll(seasonBookSize, format.changesOfSeason)
    of $playerHistories: source.takeAll(careerSeasonSize, format.changesOfSums(feeAt))
    of $managerHistories: source.takeAll(noteSize, format.changesOfNote)
    else: source.takeBytes(source.left)
  if source.left > 0: raise newException(DamagedGameError, "there is more in a file")
