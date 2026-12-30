## Saved games of the original's predecessors, CM2 95/96 and 96/97, in the form that version 2.93 of
## 97/98 for 16 megabytes gives to its own. Those of 95/96 first get the form of 96/97.
##
## All programs keep the same things in the same thirteen files, and mostly in the same order. But
## there was less room for everything, sums of money were whole numbers, and some numbers had other
## sizes. So each kind of record has a list here that says where its fields come from and go to.
## What is not in a list is new since then, and 0 unless something else is said: see also
## `original_folder.nim`.

import ../io/[bytes, season_layouts]
import stored_games

# --- Fields ---
# What becomes of a part of a record.

type
  FieldKind = enum
    same ## as many bytes as before
    narrowed ## Numbers that had two bytes have one. Of a year only the lower one counts.
    widened ## Numbers that had two bytes have four.
    money ## Whole numbers of four bytes become broken ones of eight.
    nobody ## It is new, and all its bits are set, which says that there is none.
    region, formation, style ## numbers of a byte in lists that have changed
    firstFormation ## the same for the list of 95/96, which becomes that of 96/97
  Field = object
    kind: FieldKind
    before, now: int ## where it was, and where it is
    count: int ## of bytes, or of numbers
  Shape = object
    ## A kind of record.
    before, now: int ## how many bytes it has
    fields: seq[Field]

const sizes: array[FieldKind, tuple[before, now: int]] = [(1, 1), (2, 1), (2, 4), (4, 8), (0, 1),
                                                                (1, 1), (1, 1), (1, 1), (1, 1)]

func keep(before, now, count: int): Field =
  Field(kind: same, before: before, now: now, count: count)

func narrow(before, now: int; count = 1): Field =
  Field(kind: narrowed, before: before, now: now, count: count)

func widen(before, now: int; count = 1): Field =
  Field(kind: widened, before: before, now: now, count: count)

func sums(before, now: int; count = 1): Field =
  Field(kind: money, before: before, now: now, count: count)

func noOne(now, count: int): Field = Field(kind: nobody, now: now, count: count)

func habits(before, now: int): seq[Field] =
  ## The formation that somebody likes, and the style.
  @[Field(kind: formation, before: before, now: now, count: 1),
    Field(kind: style, before: before + 1, now: now + 1, count: 1)]

func within(shape: Shape; before, now: int; count = 1): seq[Field] =
  ## The fields of records that are a part of another one, one behind the other.
  result = @[]
  for number in 0 ..< count:
    for field in shape.fields:
      var inner = field
      inner.before += before + number * shape.before
      inner.now += now + number * shape.now
      result.add inner

const
  regionsNow = [0, 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 15, 17, 18, 19, 20, 21, 22]
    ## Which number each of the regions of 96/97 has. The Caribbean, North America and Oceania were
    ## not among them.
  formationsNow = [0, 1, 2, 3, 4, 6, 9, 5, 10, 11, 12, 13, 14, 15, 16, 17, 18, 7]
    ## Which number each of those of 96/97 has. What it called 'Ajax' is 3-1-3-3 now. The last one
    ## is 3-5-2 with a sweeper, which it did not have.
  firstFormations = [0, 1, 2, 3, 4, 5, 17]
    ## Which place in that list each of those of 95/96 has. It had the sweeper instead of 'Ajax'.
  stylesNow = [1, 2, 3]
    ## Passing, direct and long balls. There is another one in front of them now.

func translate(value: char; numbers: openArray[int]): char =
  if ord(value) in 0 .. numbers.high: char(numbers[ord(value)]) else: value

func convert(field: Field; source: string; at: int; target: var string; start: int) =
  let (before, now) = (at + field.before, start + field.now)
  for i in 0 ..< field.count:
    let (one, other) = (before + i * sizes[field.kind].before, now + i * sizes[field.kind].now)
    case field.kind
    of same, narrowed: target[other] = source[one]
    of widened: target.write(other, int32(source.read(one, int16)))
    of money: target.write(other, float64(source.read(one, int32)))
    of nobody: target[other] = '\xFF'
    of region: target[other] = source[one].translate(regionsNow)
    of formation: target[other] = source[one].translate(formationsNow)
    of style: target[other] = source[one].translate(stylesNow)
    of firstFormation: target[other] = source[one].translate(firstFormations)

func takeRecords(source: var Cursor; count: int; shape: Shape; room = count): string =
  ## So many records one after the other, in a list that has room for some more now.
  if count * shape.before > source.left: raise newException(StoredError, "the data end too soon")
  result = newString(room * shape.now)
  for number in 0 ..< count:
    for field in shape.fields:
      field.convert(source.data, source.at, result, number * shape.now)
    source.at += shape.before

# --- People ---

const
  terms = Shape(before: 23, now: 25, fields: @[
    sums(0x0, 0x0), keep(0x4, 0x8, 2), narrow(0x6, 0xA), keep(0x8, 0xB, 2), narrow(0xA, 0xD),
    keep(0xC, 0xE, 11)]) ## of a contract
  ban = Shape(before: 10, now: 9, fields: @[keep(0x0, 0x0, 6), narrow(0x6, 0x6), keep(0x8, 0x7, 2)])
  player = Shape(before: 0x151, now: 0x168, fields: @[
    keep(0x8, 0x8, 2), narrow(0xA, 0xA, 3), keep(0x10, 0xD, 9), narrow(0x19, 0x16),
    keep(0x1B, 0x17, 17), sums(0x47, 0x44), keep(0x4B, 0x4C, 2), narrow(0x4D, 0x4E),
    keep(0x4F, 0x4F, 2), narrow(0x51, 0x51), keep(0x53, 0x52, 13), keep(0x78, 0x79, 1),
    sums(0x79, 0x7A), sums(0x7D, 0x82), keep(0x81, 0x8A, 1), keep(0x84, 0x8D, 30),
    keep(0xA2, 0xBF, 16),
    keep(0xD0, 0xEA, 14), # The attributes. Intelligence stands for adaptability, which is new.
    keep(0xDF, 0xF8, 10), # Behind it is how well he marks, which nobody asks for any more.
    keep(0xE9, 0x102, 34), keep(0x10B, 0x124, 66), narrow(0x14D, 0x166, 2)] &
    terms.within(0x60, 0x5F) & ban.within(0xB2, 0xCF, 3))
  manager = Shape(before: 0x27, now: 0x27, fields: @[
    keep(0x8, 0x8, 16), narrow(0x1A, 0x18), # his reputation
    narrow(0x18, 0x1A), narrow(0x18, 0x1B), # He was as good at motivating as at judging.
    keep(0x1C, 0x1C, 1), keep(0x1F, 0x1F, 8)] & habits(0x1D, 0x1D))
  human = Shape(before: 0x89B, now: 0x11FB, fields: @[
    keep(0x0, 0x0, 2 + 2 * 1100), keep(0x89A, 0x11FA, 1)])
  careerSeason = Shape(before: 22, now: 24, fields: @[
    narrow(0x0, 0x0), keep(0x2, 0x1, 4), sums(0x6, 0x5), keep(0xA, 0xD, 7), narrow(0x11, 0x14),
    keep(0x13, 0x15, 3)])
  careerNote = Shape(before: 48, now: 0x57, fields: @[
    keep(0x0, 0x0, 6), narrow(0x6, 0x6), sums(0x8, 0x7, 10)])

# --- Clubs ---

const
  feat = Shape(before: 7, now: 10, fields: @[
    narrow(0x0, 0x0), keep(0x2, 0x1, 1), widen(0x3, 0x2, 2)]) ## of a season, by somebody
  dearest = Shape(before: 16, now: 25, fields: @[
    keep(0x0, 0x0, 2), narrow(0x2, 0x2), widen(0x4, 0x3, 2), keep(0x8, 0xB, 2), sums(0xA, 0xF),
    keep(0xE, 0x17, 2)]) ## transfer
  seasonBook = Shape(before: 0xF3, now: seasonBookSize, fields: @[
    keep(0x0, 0x0, 104), # the league and 30 cups
    keep(0x68, 0xA4, 55), # the crowds, the biggest win and the biggest defeat
    narrow(0xAD, 0xEF), keep(0xAF, 0xF0, 3), widen(0xB2, 0xF3, 2), # the best average
    keep(0xC4, 0x10F, 2), narrow(0xC6, 0x111), keep(0xC8, 0x112, 7),
    widen(0xCF, 0x119, 2)] & # who scored most in a match
    feat.within(0x9F, 0xDB) & feat.within(0xA6, 0xE5) & feat.within(0xB6, 0xFB) &
    feat.within(0xBD, 0x105) & dearest.within(0xD3, 0x121, 2))
  scout = Shape(before: 3, now: 2, fields: @[keep(0x0, 0x0, 1), narrow(0x1, 0x1)])
  club = Shape(before: 0x41C, now: 0x5BA, fields: @[
    keep(0x10, 0x1C, 2), Field(kind: region, before: 0x12, now: 0x1E, count: 1),
    keep(0x13, 0x1F, 33), keep(0x36, 0x42, 2), keep(0x38, 0x45, 10), noOne(0x51, 2),
    keep(0x42, 0x53, 4), sums(0x46, 0x57), keep(0x4A, 0x67, 3), keep(0x4D, 0x6B, 89),
    keep(0xA6, 0xD8, 2), keep(0xA8, 0xDA, 66), noOne(0x11C, 4), keep(0xEA, 0x120, 69),
    keep(0x131, 0x167, 2), keep(0x133, 0x177, 82), sums(0x194, 0x1D3, 40), narrow(0x41A, 0x5B9)] &
    habits(0x34, 0x40) & habits(0x12F, 0x165) &
    scout.within(0x185, 0x1C9, 5) & seasonBook.within(0x234, thisSeasonAt) &
    seasonBook.within(0x327, allSeasonsAt))

# --- Competitions ---

const
  competition = Shape(before: 0x7BC, now: 0x7D4, fields: @[
    keep(0x14, 0x1C, 4), sums(0x18, 0x20, 4), keep(0x28, 0x40, 0x794)])
  tableLine = Shape(before: 72, now: 66, fields: @[
    keep(0x0, 0x0, 7), narrow(0x7, 0x7, 2), keep(0xB, 0x9, 3), narrow(0xE, 0xC, 4),
    keep(0x16, 0x10, 50)])
  leagueTable = Shape(before: 0x711, now: 0x67B, fields: @[
    keep(0x0, 0x0, 8), keep(0x710, 0x67A, 1)] & tableLine.within(8, 8, 25))
  sheet = Shape(before: 1056, now: 0x695, fields: @[
    keep(0x0, 0x0, 14 * 75), keep(0x41A, 0x690, 2), narrow(0x41C, 0x692), keep(0x41E, 0x693, 2)])
    ## with the matches of a day
  leagueDay = Shape(before: 30, now: 50, fields: @[keep(0, 0, 30)])
    ## what a day is to each division

# --- Awards and transfers ---

const
  # Only one country is played, which can be England or Scotland. As nothing here says which it is,
  # both get its awards, and only those of the right one are ever read.
  playedCountries = [0, 2] ## by their numbers in lists of awards
  divisionAwards = Shape(before: 13, now: 0x19, fields: @[
    keep(0x0, 0x0, 1), widen(0x1, 0x1, 6)]) ## of the top scorer and the manager

func awardsOf(country: int): seq[Field] =
  ## The three players of the year in a country, and what each division has.
  const (awardsNow, divisions, countryNow) = ([0xD, 0x9D, 0x12D], 4, 0x64)
  result = divisionAwards.within(0x19, 0x1BD + countryNow * country, divisions)
  for award, start in awardsNow:
    for part in 0 .. 2: # the two names and the club
      result.add widen(0x7 + 6 * award + 2 * part, start + 4 * country + 0x30 * part)
  result.add keep(0x4D, 0x66D + 2 * country, 2) # for fair play

const
  seasonAwards = Shape(before: 79, now: annualAwardsSize, fields: @[
    keep(0x0, 0x0, 1), widen(0x1, 0x1, 3)] &
    awardsOf(playedCountries[0]) & awardsOf(playedCountries[1]))
  monthAwards = Shape(before: 16, now: 192, fields: @[
    keep(0x0, 16 * playedCountries[0], 16), keep(0x0, 16 * playedCountries[1], 16)])
  transfer = Shape(before: 17, now: 21, fields: @[
    keep(0x0, 0x0, 11), sums(0xB, 0xB), keep(0xF, 0x13, 2)])
  exchange = Shape(before: 33, now: 39, fields: @[keep(0x0, 0x0, 4), sums(0x4, 0x4)] &
    terms.within(0x8, 0xC)) ## of a player who is offered instead of money
  bid = Shape(before: 141, now: 165, fields: @[
    keep(0x0, 0x0, 6), sums(0x6, 0x6), keep(0xA, 0xE, 2), keep(0x6F, 0x85, 5)] &
    exchange.within(0xC, 0x10, 3) & terms.within(0x74, 0x8A))
  deal = Shape(before: 713, now: 0x341, fields: @[
    keep(0x0, 0x0, 7), keep(0x2C8, 0x340, 1)] & bid.within(0x7, 0x7, 5))

# --- Reports of matches ---

const
  appearance = Shape(before: 44, now: 51, fields: @[
    keep(0x0, 0x0, 2), widen(0x2, 0x2, 2), keep(0x6, 0xA, 30), keep(0x24, 0x2B, 8)])
  report = Shape(before: 0x700, now: 0x887, fields: @[
    keep(0x0, 0x0, 10), keep(0xA, 0x21, 30), keep(0x5A8, 0x69F, 176), keep(0x6F4, 0x87B, 12)] &
    appearance.within(0x28, 0x3F, 32))
  (zonesBefore, zonesNow, zoneLists) = (0x658, 0x74F, 6) ## three for each side
  (zoneCountBefore, zoneCountNow, zonesInRow) = (13, 25, 4) ## with the own goal in front

func spreadZones(source: string; target: var string) =
  ## The pitch had three rows of zones where it has six now, so half of what was in one goes to
  ## each of the two in its place.
  template at(start, list, size, zone: int): int = start + sizeof(int16) * (list * size + zone)
  for list in 0 ..< zoneLists:
    target.write(at(zonesNow, list, zoneCountNow, 0),
                 source.read(at(zonesBefore, list, zoneCountBefore, 0), int16))
    for zone in 0 ..< zoneCountBefore - 1:
      let count = source.read(at(zonesBefore, list, zoneCountBefore, zone + 1), int16)
      let near = 2 * zonesInRow * (zone div zonesInRow) + zone mod zonesInRow + 1
      target.write(at(zonesNow, list, zoneCountNow, near), count - count div 2)
      target.write(at(zonesNow, list, zoneCountNow, near + zonesInRow), count div 2)

func takeReport(source: var Cursor): string =
  if source.left < report.before: raise newException(StoredError, "the data end too soon")
  let before = source.data[source.at ..< source.at + report.before]
  result = source.takeRecords(1, report)
  before.spreadZones(result)

# --- Files ---

const
  (tableCount, tableRoom) = (75, 80)
  (sheetCount, sheetRoom) = (200, 300)
  (clubCount, clubRoom) = (1100, 2300)
  (humanCount, humanRoom) = (8, 16)
  (nameCount, nameRoom) = (13000, 45000)
  (transferCount, transferRoom) = (2000, 4000)
  noText = "\0\0"

func takeText(source: var Cursor): string =
  ## With its length in front of it.
  result = source.takeBytes(sizeof(uint16))
  result.add source.takeBytes(int(result.read(0, uint16)))

func takeTable(source: var Cursor; texts: int; shape: Shape): string =
  ## Records with their number in front of them, and each with so many texts in front of it.
  result = source.takeBytes(sizeof(uint16))
  for _ in 1 .. int(result.read(0, uint16)):
    for _ in 1 .. texts: result.add source.takeText
    result.add source.takeRecords(1, shape)

func takeNames(source: var Cursor): string =
  ## All names, and then where in the alphabet each is.
  const
    record = Shape(before: 11, now: 13, fields: @[
      keep(0x4, 0x4, 3), widen(0x7, 0x7), keep(0x9, 0xB, 2)])
    position = Shape(before: 2, now: 4, fields: @[widen(0x0, 0x0)])
  let count = int(source.takeNumber(uint16))
  result = newString(sizeof(uint32))
  result.write(0, uint32(count))
  for _ in 1 .. count: result.add source.takeText & source.takeRecords(1, record)
  result.add source.takeRecords(nameCount, position, nameRoom)

func takeFacts(source: var Cursor): string =
  ## The date, the clock, and which country is played.
  const (beforePlayed, playedNow, hostGrounds) = (429, 9, 20)
  var priceLevel = newString(sizeof(float64))
  priceLevel.write(0, 1.0) # by which all prices are multiplied, in every game of version 2.93
  result = source.takeBytes(beforePlayed) & source.takeBytes(2)
  result.add newString(playedNow - 2) & source.takeBytes(source.left)
  result.add "\0" & priceLevel & newString(hostGrounds) & "\0"

func takeCalendar(source: var Cursor): string =
  const (beforeSheets, days) = (0x344, 32 * 13)
  source.takeBytes(beforeSheets) & source.takeRecords(sheetCount, sheet, sheetRoom) &
    source.takeRecords(days, leagueDay)

func takeTransfers(source: var Cursor): string =
  const dealCount = 250
  source.takeRecords(transferCount, transfer, transferRoom) & source.takeBytes(sizeof(uint16)) &
    source.takeRecords(dealCount, deal) & source.takeBytes(sizeof(uint16))

func takeAwards(source: var Cursor): string =
  const (seasons, months) = (16, 12)
  source.takeRecords(seasons, seasonAwards) & source.takeRecords(months, monthAwards)

func takeClubs(source: var Cursor): string =
  ## They had only English names, and what their people are called is not known here. The dearest
  ## transfer of the world is not known either.
  const (positionSize, dearestSize) = (sizeof(uint16), 25)
  result = source.takeBytes(sizeof(uint16))
  for _ in 1 .. int(result.read(0, uint16)):
    let (shortName, longName) = (source.takeText, source.takeText)
    result.add longName & shortName & shortName & longName & noText
    result.add source.takeText & source.takeText # the town and the ground
    result.add source.takeRecords(1, club)
  result.add source.takeBytes(clubCount * positionSize)
  result.add newString((clubRoom - clubCount) * positionSize + dearestSize)

func takeAll(source: var Cursor; shape: Shape): string =
  ## The same kind of record up to the end.
  source.takeRecords(source.left div shape.before, shape)

# --- 95/96 ---
# Its records only lack a few bytes that those of 96/97 have. What is new there is said here. And a
# text has its length in one byte in front of it, not in two.

const
  firstTerms = Shape(before: 22, now: 23, fields: @[
    keep(0x0, 0x0, 21), keep(0x15, 0x16, 1)]) # the last clause of a contract
  firstPlayer = Shape(before: 0x14E, now: 0x151, fields: @[
    keep(0x8, 0x8, 0x26), keep(0x46, 0x47, 21), # a number that nobody asks for now
    keep(0x5B, 0x5D, 3), # the same clause
    keep(0x74, 0x77, 0xDA)] & firstTerms.within(0x5E, 0x60))
  firstManager = Shape(before: 0x26, now: 0x27, fields: @[
    keep(0x8, 0x8, 20), # against whom he bears a grudge
    Field(kind: firstFormation, before: 0x1C, now: 0x1D, count: 1), keep(0x1D, 0x1E, 9)])
  firstHuman = Shape(before: 0x868, now: 0x89B, fields: @[
    keep(0x0, 0x0, 0x868)]) # room for more clubs, and whether somebody is on holiday
  firstClub = Shape(before: 0x410, now: 0x41C, fields: @[
    keep(0x10, 0x10, 4), keep(0x14, 0x16, 30), # how developed a country is
    Field(kind: firstFormation, before: 0x32, now: 0x34, count: 1), keep(0x33, 0x35, 24),
    keep(0x4B, 0x57, 0xD8), # ten bytes that nobody asks for
    Field(kind: firstFormation, before: 0x123, now: 0x12F, count: 1), keep(0x124, 0x130, 0x2EC)])
  firstCompetition = Shape(before: 0x7B8, now: 0x7BC, fields: @[
    keep(0x10, 0x14, 0x7A8)]) # the name of a photo
  firstExchange = Shape(before: 32, now: 33, fields: @[
    keep(0x0, 0x0, 8), keep(0x1E, 0x1F, 2)] & firstTerms.within(0x8, 0x8))
  firstBid = Shape(before: 137, now: 141, fields: @[
    keep(0x0, 0x0, 12), keep(0x6C, 0x6F, 5), keep(0x87, 0x8B, 2)] &
    firstExchange.within(0xC, 0xC, 3) & firstTerms.within(0x71, 0x74))
  firstDeal = Shape(before: 693, now: 713, fields: @[
    keep(0x0, 0x0, 7), keep(0x2B4, 0x2C8, 1)] & firstBid.within(0x7, 0x7, 5))

func takeShortText(source: var Cursor): string =
  ## With its length as 96/97 has it.
  let length = source.takeBytes(1)
  length & "\0" & source.takeBytes(ord(length[0]))

func takeFirstTable(source: var Cursor; texts: int; shape: Shape; newTexts = ""): string =
  ## Records with their number in front of them, and each with so many texts in front of it. The new
  ## ones come after those.
  result = source.takeBytes(sizeof(uint16))
  for _ in 1 .. int(result.read(0, uint16)):
    for _ in 1 .. texts: result.add source.takeShortText
    result.add newTexts & source.takeRecords(1, shape)

func takeFirstNames(source: var Cursor): string =
  ## A few of them were of a kind of their own, which the places have taken in.
  const (recordSize, kindAt, others, places, firstNameCount) = (11, 4, '\6', '\5', 12500)
  result = source.takeBytes(sizeof(uint16))
  for _ in 1 .. int(result.read(0, uint16)):
    result.add source.takeShortText
    var name = source.takeBytes(recordSize)
    if name[kindAt] == others: name[kindAt] = places
    result.add name
  result.add source.takeBytes(source.left)
  result.add newString((nameCount - firstNameCount) * sizeof(uint16))

func fromFirst(contents, file: string): string =
  ## A file of 95/96 as 96/97 would have it.
  const
    firstClubCount = 1075
    ownRule = "\1" # Teams may only have so many foreigners, as in a new game of 97/98.
    dealCount = 250
  var source = Cursor(data: contents)
  case file
  of "nmdata": result = source.takeFirstNames
  of factsFile: result = source.takeBytes(source.left) & ownRule
  of "trdata":
    result = source.takeBytes(transferCount * transfer.before + sizeof(uint16))
    result.add source.takeRecords(dealCount, firstDeal)
  of "cpdata": result = source.takeFirstTable(texts = 4, firstCompetition, newTexts = noText)
  of "tmdata":
    result = source.takeFirstTable(texts = 4, firstClub) & source.takeBytes(source.left)
    result.add newString((clubCount - firstClubCount) * sizeof(uint16))
  of "pldata": result = source.takeFirstTable(texts = 2, firstPlayer)
  of "mgdata":
    result = source.takeFirstTable(texts = 2, firstManager) & source.takeBytes(1)
    result.add source.takeRecords(humanCount, firstHuman)
  else: result = ""
  result.add source.takeBytes(source.left)

func fromPredecessor*(contents, file: string; version: GameVersion): string =
  ## A file of a saved game as version 2.93 for 16 megabytes would have it. Raises an exception if
  ## it is damaged, unless `stored_games.nim` finds that out.
  var source = Cursor(data: if version == version9596: contents.fromFirst(file) else: contents)
  result = case file
    of "nmdata": source.takeNames
    of factsFile: source.takeFacts
    of "fxdata": source.takeCalendar
    of "trdata": source.takeTransfers
    of "awdata": source.takeAwards
    of "cpdata":
      source.takeTable(texts = 5, competition) &
        source.takeRecords(tableCount, leagueTable, tableRoom)
    of "tmdata": source.takeClubs
    of "pldata": source.takeTable(texts = 2, player)
    of "mgdata":
      source.takeTable(texts = 2, manager) & source.takeBytes(1) &
        source.takeRecords(humanCount, human, humanRoom)
    of $clubHistories: source.takeAll(seasonBook)
    of $playerHistories: source.takeAll(careerSeason)
    of $managerHistories: source.takeAll(careerNote)
    of $matchFacts:
      var reports = ""
      while source.left > 0: reports.add source.takeReport
      reports
    else: ""
  if source.left > 0: raise newException(DamagedGameError, "there is more in a file")
