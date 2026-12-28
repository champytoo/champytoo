## The matches of each day of the season in the original's memory.

import std/options
import ../sim/[calendar, fixtures, lists, matches]
import guest_memory, layout

type
  FixtureRecord {.packed.} = object
    ## Most numbers have only some of the bits. The others stay as they are.
    competition, round: uint8
    home, away, ground: uint16
    isAnnouncedAndHomeGoals: uint8
    awayGoals: uint8
    decisionAndShown: uint8
    report: uint16
    isPlayed: uint8

const
  sheetsAt = 0x1F3AA0'u32.listed ## for each day and month, the number of its sheet, or below 0
  sheetsSize = 0x340
  monthsOfDay = 13
  usedSheetsAt = 0xA3AF36'u32.listed
  mostSheets = 299
  fixturesAt = 0x97F6A4'u32.listed ## the sheets, one after the other
  allSheetsSize = 0x7B69C
  sheetSize = 0x695'u32
  mostFixtures = 120 ## on a sheet
  dateAt = 0x690'u32 ## in a sheet
  countAt = 0x693'u32
  firstYear = 1900
  reportCountAt = 0xA3AF2E'u32.listed
  mostReports = 7000
  leagueDaysAt = 0x562C60'u32.listed ## for each day, month and division
  leagueDaysSize = 0x5140
  (leagueDaySize, leagueMonthSize) = (650, 50)
  # The bits of the numbers.
  smallBits = 0x7F'u8
  clubBits = 0xFFF'u16
  goalBits = 0x1F'u8
  homeGoalsShift = 2
  flagBits = 0x3'u8
  decisionBits = 0xF'u8
  shownBits = 0x70'u8
  shownShift = 4
  reportBits = 0x3FFF'u16

const calendarPlaces*: array[3, MemoryPlace] = [
  (sheetsAt, sheetsSize), (fixturesAt, allSheetsSize), (usedSheetsAt, sizeof(int16))]
  ## Where everything about new matches is.

func signExtend(number, bits: int): int =
  ## A number in its lowest bits, of which the highest is the sign.
  let rest = number and ((1 shl bits) - 1)
  if rest >= 1 shl (bits - 1): rest - (1 shl bits) else: rest

func toClub(number: uint16): ClubId = ClubId(number and clubBits)

func store[T: SomeUnsignedInt](number: var T; bits: T; value: int; shift = 0) =
  ## Change only these bits of a number.
  number = (number and not bits) or (T(value and int(high(T))) shl shift and bits)

func toFixture(record: FixtureRecord; date: Date; place: int): Fixture =
  let report = signExtend(int(record.report), 14)
  Fixture(date: date, place: place,
          competition: CompetitionId(signExtend(int(record.competition), 7)),
          round: signExtend(int(record.round), 7),
          teams: [record.home.toClub, record.away.toClub], ground: record.ground.toClub,
          isPlayed: (record.isPlayed and flagBits) != 0,
          goals: [signExtend(int(record.isAnnouncedAndHomeGoals shr homeGoalsShift), 5),
                  signExtend(int(record.awayGoals), 5)],
          decision: Decision(record.decisionAndShown and decisionBits),
          isAnnounced: (record.isAnnouncedAndHomeGoals and flagBits) != 0,
          isToBeShown: (record.decisionAndShown and shownBits) != 0,
          report: if report != 0: some(report) else: none(int))

func store(record: var FixtureRecord; fixture: Fixture) =
  ## Not the date and the place, nor how the match ended.
  record.competition.store smallBits, int(fixture.competition)
  record.round.store smallBits, fixture.round
  record.home.store clubBits, int(fixture.teams[homeSide])
  record.away.store clubBits, int(fixture.teams[awaySide])
  record.ground.store clubBits, int(fixture.ground)
  record.isAnnouncedAndHomeGoals.store flagBits, int(fixture.isAnnounced)
  record.isPlayed.store flagBits, int(fixture.isPlayed)
  record.decisionAndShown.store shownBits, int(fixture.isToBeShown), shownShift
  record.report.store reportBits, fixture.report.get(0)

func sheetPlace(date: Date): Address = sheetsAt + uint32(2 * (date.day * monthsOfDay + date.month))

func findSheet(memory: GuestMemory; date: Date): Option[Address] =
  ## Where the matches of a day are. The calendar has room for one season, so the year does not
  ## matter.
  let sheet = memory.read(date.sheetPlace, int16)
  if sheet < 0: none(Address) else: some(fixturesAt + uint32(sheet) * sheetSize)

func hasRoomForFixtures*(memory: GuestMemory): bool =
  ## Are there no more days and matches than there is room for? A damaged saved game can have more.
  if memory.read(usedSheetsAt, int16) notin 0'i16 .. int16(mostSheets): return false
  for place in 0 ..< sheetsSize div 2:
    let sheet = memory.read(sheetsAt + uint32(2 * place), int16)
    if sheet >= mostSheets: return false
    if sheet >= 0 and memory.read(fixturesAt + uint32(sheet) * sheetSize + countAt, int16) notin
        0'i16 .. int16(mostFixtures): return false
  true

func countFixtures*(memory: GuestMemory; date: Date): int =
  ## How many matches a day has.
  let sheet = memory.findSheet(date)
  if sheet.isSome: max(0, int(memory.read(sheet.get + countAt, int16))) else: 0

func readFixtures*(memory: GuestMemory; date: Date; club = none(ClubId)): seq[Fixture] =
  ## The matches of a day, all or those of one club.
  let count = memory.countFixtures(date)
  if count == 0: return
  let records = memory.view(memory.findSheet(date).get, count, FixtureRecord)
  result = @[]
  for i in 0 ..< count:
    if club.isNone or club.get in [records[i].home.toClub, records[i].away.toClub]:
      result.add records[i].toFixture(date, i)

func listMatchDays*(memory: GuestMemory): seq[Date] =
  ## The days that have a sheet, in the order in which they got it.
  result = @[]
  for number in 0 ..< int(memory.read(usedSheetsAt, int16)):
    let start = fixturesAt + uint32(number) * sheetSize + dateAt
    result.add Date(day: int(memory.read(start, uint8)), month: int(memory.read(start + 1, uint8)),
                    year: firstYear + int(memory.read(start + 2, uint8)))

proc startSheet(memory: GuestMemory; date: Date): Address =
  ## Give a day room for its matches.
  let number = memory.read(usedSheetsAt, int16)
  if number >= mostSheets: raise newException(ValueError, "there are too many days with matches")
  memory.write(date.sheetPlace, number)
  memory.write(usedSheetsAt, number + 1)
  result = fixturesAt + uint32(number) * sheetSize
  for i, part in [date.day, date.month, date.year - firstYear]:
    memory.write(result + dateAt + uint32(i), uint8(part))
  memory.write(result + countAt, 0'i16)

proc addFixture*(memory: GuestMemory; fixture: Fixture) =
  ## Put a match behind the others of its day.
  let sheet = memory.findSheet(fixture.date)
  let start = if sheet.isSome: sheet.get else: memory.startSheet(fixture.date)
  let count = memory.read(start + countAt, int16)
  if count >= mostFixtures: raise newException(ValueError, "there are too many matches on a day")
  memory.view(start, count + 1, FixtureRecord)[count].store(fixture)
  memory.write(start + countAt, count + 1)

proc changeFixture*(memory: GuestMemory; fixture: Fixture) =
  ## Store what was changed about a match, unless it is how it ended.
  let start = memory.findSheet(fixture.date).get
  memory.view(start, fixture.place + 1, FixtureRecord)[fixture.place].store(fixture)

proc storeResult*(memory: GuestMemory; fixture: Fixture) =
  ## Store how a match ended, with the number of its report.
  let start = memory.findSheet(fixture.date).get
  let record = addr memory.view(start, fixture.place + 1, FixtureRecord)[fixture.place]
  record.isAnnouncedAndHomeGoals.store goalBits shl homeGoalsShift, fixture.goals[homeSide],
                                       homeGoalsShift
  record.awayGoals.store goalBits, fixture.goals[awaySide]
  record.decisionAndShown.store decisionBits, ord(fixture.decision)
  record.isPlayed.store flagBits, int(fixture.isPlayed)
  record.report.store reportBits, fixture.report.get(0)

func countReports*(memory: GuestMemory): int = int(memory.read(reportCountAt, int16))
  ## How many reports there are of the matches of this season.

proc countReport*(memory: GuestMemory): int =
  ## The number for the report of one more match.
  result = memory.countReports + 1
  if result > mostReports: raise newException(ValueError, "there are too many reports of matches")
  memory.write(reportCountAt, int16(result))

proc removeFixture*(memory: GuestMemory; date: Date; place: int) =
  ## Take a match off its day. The last one takes its place.
  let start = memory.findSheet(date).get
  let count = memory.countFixtures(date)
  let records = memory.view(start, count, FixtureRecord)
  records[place] = records[count - 1]
  memory.write(start + countAt, int16(count - 1))

proc orderFixtures*(memory: GuestMemory; date: Date; order: seq[int]) =
  ## Give the matches of a day another order: first the one that is at the first of these places.
  let start = memory.findSheet(date)
  if start.isNone: return
  let records = memory.view(start.get, order.len, FixtureRecord)
  var ordered: seq[FixtureRecord]
  for place in order: ordered.add records[place]
  for i, record in ordered: records[i] = record

func leagueUsePlace(date: Date; division: CompetitionId): Address =
  leagueDaysAt + uint32(date.day * leagueDaySize + date.month * leagueMonthSize + int(division))

func readLeagueUse*(memory: GuestMemory; date: Date; division: CompetitionId): LeagueUse =
  LeagueUse(memory.read(date.leagueUsePlace(division), uint8))

proc writeLeagueUse*(memory: GuestMemory; date: Date; division: CompetitionId; use: LeagueUse) =
  memory.write(date.leagueUsePlace(division), uint8(ord(use)))

proc clearCalendar*(memory: GuestMemory) =
  ## Make room for the matches of a new season.
  let sheets = memory.view(sheetsAt, sheetsSize, uint8)
  for i in 0 ..< sheetsSize: sheets[i] = 0xFF
  let fixtures = memory.view(fixturesAt, allSheetsSize, uint8)
  for i in 0 ..< allSheetsSize: fixtures[i] = 0
  let days = memory.view(leagueDaysAt, leagueDaysSize, uint8)
  for i in 0 ..< leagueDaysSize: days[i] = 0
  memory.write(reportCountAt, 0'i16)
  memory.write(usedSheetsAt, 0'i16)
