## The matches of each day of the season in the original's memory.

import std/options
import ../io/meanings
import ../sim/[calendar, lists]
import ../sim/competitions/fixtures
import ../sim/matches/matches
import addresses, original_memory

type
  FixtureRecord* {.packed.} = object
    ## Most numbers have only some of the bits. The others stay as they are.
    competition*, round*: uint8
    home*, away*, ground*: uint16
    isAnnouncedAndHomeGoals*: uint8
    awayGoals*: uint8
    decisionAndShown*: uint8
    report*: uint16
    isPlayed*: uint8

const
  sheetsAt* = 0x1F3AA0'u32.listed ## for each day and month, the number of its sheet, or below 0
  sheetsSize* = 0x340
  monthsOfDay = 13
  usedSheetsAt* = 0xA3AF36'u32.listed
  mostSheets* = 299
  fixturesAt* = 0x97F6A4'u32.listed ## the sheets, one after the other
  sheetSize* = 0x695'u32
  mostFixtures* = 120 ## on a sheet
  dateAt* = 0x690'u32 ## in a sheet
  countAt* = 0x693'u32
  firstYear = 1900
  reportCountAt* = 0xA3AF2E'u32.listed
  leagueDaysAt* = 0x562C60'u32.listed ## for each day, month and division
  (leagueDaySize, leagueMonthSize) = (650, 50)
  # The bits of the numbers.
  clubBits* = 0xFFF'u16
  homeGoalsShift* = 2
  flagBits* = 0x3'u8
  decisionBits* = 0xF'u8
  shownBits* = 0x70'u8

func signExtend(number, bits: int): int =
  ## A number in its lowest bits, of which the highest is the sign.
  let rest = number and ((1 shl bits) - 1)
  if rest >= 1 shl (bits - 1): rest - (1 shl bits) else: rest

func toClub(number: uint16): ClubId = ClubId(number and clubBits)

func countGoals(bits: int; isPlayed: bool): int =
  ## The original has five bits for them, and takes 16 goals in a match for -16.
  const goalBits = 5
  if isPlayed: bits and ((1 shl goalBits) - 1) else: signExtend(bits, goalBits)

func toFixture(record: FixtureRecord; date: Date; place: int): Fixture =
  let report = signExtend(int(record.report), 14)
  let isPlayed = (record.isPlayed and flagBits) != 0
  Fixture(date: date, place: place,
          competition: CompetitionId(signExtend(int(record.competition), 7)),
          round: signExtend(int(record.round), 7),
          teams: [record.home.toClub, record.away.toClub], ground: record.ground.toClub,
          isPlayed: isPlayed,
          goals: [countGoals(int(record.isAnnouncedAndHomeGoals shr homeGoalsShift), isPlayed),
                  countGoals(int(record.awayGoals), isPlayed)],
          decision: meaning(record.decisionAndShown and decisionBits, Decision),
          isAnnounced: (record.isAnnouncedAndHomeGoals and flagBits) != 0,
          isToBeShown: (record.decisionAndShown and shownBits) != 0,
          report: if report != 0: some(report) else: none(int))

func sheetPlace*(date: Date): Address = sheetsAt + uint32(2 * (date.day * monthsOfDay + date.month))

func findSheet*(memory: OriginalMemory; date: Date): Option[Address] =
  ## Where the matches of a day are. The calendar has room for one season, so the year does not
  ## matter.
  let sheet = memory.read(date.sheetPlace, int16)
  if sheet < 0: none(Address) else: some(fixturesAt + uint32(sheet) * sheetSize)

func hasRoomForFixtures*(memory: OriginalMemory): bool =
  ## Are there no more days and matches than there is room for? A damaged saved game can have more.
  if memory.read(usedSheetsAt, int16) notin 0'i16 .. int16(mostSheets): return false
  for place in 0 ..< sheetsSize div 2:
    let sheet = memory.read(sheetsAt + uint32(2 * place), int16)
    if sheet >= mostSheets: return false
    if sheet >= 0 and memory.read(fixturesAt + uint32(sheet) * sheetSize + countAt, int16) notin
        0'i16 .. int16(mostFixtures): return false
  true

func countFixtures*(memory: OriginalMemory; date: Date): int =
  ## How many matches a day has.
  let sheet = memory.findSheet(date)
  if sheet.isSome: max(0, int(memory.read(sheet.get + countAt, int16))) else: 0

func readFixtures*(memory: OriginalMemory; date: Date; club = none(ClubId)): seq[Fixture] =
  ## The matches of a day, all or those of one club.
  let count = memory.countFixtures(date)
  if count == 0: return
  let records = memory.view(memory.findSheet(date).get, count, FixtureRecord)
  result = @[]
  for i in 0 ..< count:
    if club.isNone or club.get in [records[i].home.toClub, records[i].away.toClub]:
      result.add records[i].toFixture(date, i)

func listMatchDays*(memory: OriginalMemory): seq[Date] =
  ## The days that have a sheet, in the order in which they got it.
  result = @[]
  for number in 0 ..< int(memory.read(usedSheetsAt, int16)):
    let start = fixturesAt + uint32(number) * sheetSize + dateAt
    result.add Date(day: int(memory.read(start, uint8)), month: int(memory.read(start + 1, uint8)),
                    year: firstYear + int(memory.read(start + 2, uint8)))

func countReports*(memory: OriginalMemory): int = int(memory.read(reportCountAt, int16))
  ## How many reports there are of the matches of this season.

func leagueUsePlace*(date: Date; division: CompetitionId): Address =
  leagueDaysAt + uint32(date.day * leagueDaySize + date.month * leagueMonthSize + int(division))

func readLeagueUse*(memory: OriginalMemory; date: Date; division: CompetitionId): LeagueUse =
  memory.read(date.leagueUsePlace(division), uint8).meaning(LeagueUse)
