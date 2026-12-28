## Changes to the matches of each day while the original runs. `fixture_reader.nim` reads them.

import std/options
import original_saves/[addresses, fixture_reader, original_memory]
import sim/[calendar, fixtures, lists, matches]
export fixture_reader

const
  firstYear = 1900
  allSheetsSize = 0x7B69C
  calendarPlaces*: array[3, MemoryPlace] = [
    (sheetsAt, sheetsSize), (fixturesAt, allSheetsSize), (usedSheetsAt, sizeof(int16))]
    ## Where everything about new matches is.
  mostReports = 7000
  leagueDaysSize = 0x5140
  smallBits = 0x7F'u8
  goalBits = 0x1F'u8
  shownShift = 4
  reportBits = 0x3FFF'u16

func store[T: SomeUnsignedInt](number: var T; bits: T; value: int; shift = 0) =
  ## Change only these bits of a number.
  number = (number and not bits) or (T(value and int(high(T))) shl shift and bits)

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

proc startSheet(memory: OriginalMemory; date: Date): Address =
  ## Give a day room for its matches.
  let number = memory.read(usedSheetsAt, int16)
  if number >= mostSheets: raise newException(ValueError, "there are too many days with matches")
  memory.write(date.sheetPlace, number)
  memory.write(usedSheetsAt, number + 1)
  result = fixturesAt + uint32(number) * sheetSize
  for i, part in [date.day, date.month, date.year - firstYear]:
    memory.write(result + dateAt + uint32(i), uint8(part))
  memory.write(result + countAt, 0'i16)

proc addFixture*(memory: OriginalMemory; fixture: Fixture) =
  ## Put a match behind the others of its day.
  let sheet = memory.findSheet(fixture.date)
  let start = if sheet.isSome: sheet.get else: memory.startSheet(fixture.date)
  let count = memory.read(start + countAt, int16)
  if count >= mostFixtures: raise newException(ValueError, "there are too many matches on a day")
  memory.view(start, count + 1, FixtureRecord)[count].store(fixture)
  memory.write(start + countAt, count + 1)

proc changeFixture*(memory: OriginalMemory; fixture: Fixture) =
  ## Store what was changed about a match, unless it is how it ended.
  let start = memory.findSheet(fixture.date).get
  memory.view(start, fixture.place + 1, FixtureRecord)[fixture.place].store(fixture)

proc storeResult*(memory: OriginalMemory; fixture: Fixture) =
  ## Store how a match ended, with the number of its report.
  let start = memory.findSheet(fixture.date).get
  let record = addr memory.view(start, fixture.place + 1, FixtureRecord)[fixture.place]
  record.isAnnouncedAndHomeGoals.store goalBits shl homeGoalsShift, fixture.goals[homeSide],
                                       homeGoalsShift
  record.awayGoals.store goalBits, fixture.goals[awaySide]
  record.decisionAndShown.store decisionBits, ord(fixture.decision)
  record.isPlayed.store flagBits, int(fixture.isPlayed)
  record.report.store reportBits, fixture.report.get(0)

proc countReport*(memory: OriginalMemory): int =
  ## The number for the report of one more match.
  result = memory.countReports + 1
  if result > mostReports: raise newException(ValueError, "there are too many reports of matches")
  memory.write(reportCountAt, int16(result))

proc removeFixture*(memory: OriginalMemory; date: Date; place: int) =
  ## Take a match off its day. The last one takes its place.
  let start = memory.findSheet(date).get
  let count = memory.countFixtures(date)
  let records = memory.view(start, count, FixtureRecord)
  records[place] = records[count - 1]
  memory.write(start + countAt, int16(count - 1))

proc orderFixtures*(memory: OriginalMemory; date: Date; order: seq[int]) =
  ## Give the matches of a day another order: first the one that is at the first of these places.
  let start = memory.findSheet(date)
  if start.isNone: return
  let records = memory.view(start.get, order.len, FixtureRecord)
  var ordered: seq[FixtureRecord]
  for place in order: ordered.add records[place]
  for i, record in ordered: records[i] = record

proc writeLeagueUse*(memory: OriginalMemory; date: Date; division: CompetitionId; use: LeagueUse) =
  memory.write(date.leagueUsePlace(division), uint8(ord(use)))

proc clearCalendar*(memory: OriginalMemory) =
  ## Make room for the matches of a new season.
  let sheets = memory.view(sheetsAt, sheetsSize, uint8)
  for i in 0 ..< sheetsSize: sheets[i] = 0xFF
  let fixtures = memory.view(fixturesAt, allSheetsSize, uint8)
  for i in 0 ..< allSheetsSize: fixtures[i] = 0
  let days = memory.view(leagueDaysAt, leagueDaysSize, uint8)
  for i in 0 ..< leagueDaysSize: days[i] = 0
  memory.write(reportCountAt, 0'i16)
  memory.write(usedSheetsAt, 0'i16)
