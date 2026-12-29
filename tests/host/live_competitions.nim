## Draws, matches, tables and grounds of competitions in the memory of the running original.

import std/options
import io/[layouts, records]
import original_saves/[competition_reader, fixture_reader, game_reader, original_memory]
import sim/[calendar, games, lists]
import sim/competitions/[cup_draws, fixtures, standings, tables]
import sim/matches/[contests, match_tasks, matches]
from io/bytes import firstYear

export competition_reader, fixture_reader

# --- Live draws ---
# The draws of cups while the original runs. `competition_reader.nim` has what a saved game shows
# of them.

const
  (lastWinnerAt, lastSecondAt) = (0x5D7'u32, 0x5D9'u32)
  nothing = -1'i16

func isInRound*(memory: OriginalMemory; team: ClubId; cup: CompetitionId): bool =
  ## Is a team in the current round of a cup?
  var competition: Competition
  memory.refresh(cup, competition)
  memory.readDraw(cup).hasInRound(competition, team)

proc storeTies*(memory: OriginalMemory; cup: CompetitionId; ties: seq[Tie]) =
  ## Keep who meets whom. The mark of a match that is arranged stays where it is.
  for line, tie in ties:
    let teams: array[DrawColumn, Option[ClubId]] =
      [tie.home.team, tie.home.other, tie.away.team, tie.away.other]
    for column, team in teams:
      let place = cup.cell(column, line)
      if tie.isArranged and memory.read(place, int16) == arranged: continue
      memory.write(place, if team.isSome: int16(team.get) else: nothing)

func readLastFinal*(memory: OriginalMemory; competition: CompetitionId): (ClubId, ClubId) =
  ## The newest line of the history: who was first and second.
  let start = competition.placeOf.address
  (ClubId(memory.read(start + lastWinnerAt, int16)),
   ClubId(memory.read(start + lastSecondAt, int16)))

# --- Live fixtures ---
# Changes to the matches of each day while the original runs. `fixture_reader.nim` reads them.

const
  allSheetsSize = 0x7B69C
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

# --- Live tables ---
# Changes to the tables of competitions and to who takes part in them, and questions about them
# that only the rules beside the running original ask.

const
  groupsAt = 0x4F'u32 ## in a competition

proc writeEntrants*(memory: OriginalMemory; competition: CompetitionId; teams: seq[ClubId]) =
  let start = competition.placeOf.address
  memory.write(start + entrantCountAt, int8(teams.len))
  for i, team in teams: memory.write(start + entrantsAt + uint32(2 * i), int16(team))

func countGroups*(memory: OriginalMemory; competition: CompetitionId): int =
  int(memory.read(competition.placeOf.address + groupsAt, int8))

proc writeTable*(memory: OriginalMemory; competition: CompetitionId; group: int;
                 table: LeagueTable) =
  ## Keep a table with all its lines.
  let number = memory.findTable(competition, group)
  var fields = table
  competition_reader.open(memory, number, isWriting = true).exchange(fields)
  memory.write(tablesAt + uint32(number * tableSize) + teamsInTableAt, int8(table.lines.len))
  for i, line in fields.lines.mpairs:
    memory.openLine(number, i, isWriting = true).exchange(line)

func readTableOf*(memory: OriginalMemory; competition: CompetitionId; club: ClubId):
                  Option[LeagueTable] =
  ## The table of a competition that a club is in. In groups there is more than one.
  for group in 0 ..< memory.countGroups(competition):
    let table = memory.readTable(competition, group)
    if table.findLine(club).isSome: return some(table)
  none(LeagueTable)

# --- Live grounds ---
# Changes to the grounds of a great competition of countries.

proc writeHostGrounds*(memory: OriginalMemory; grounds: seq[ClubId]) =
  for i, ground in grounds: memory.write(listAt + uint32(2 * i), int16(ground))

# --- Table places ---
# Where teams are in the tables of the original's memory.

const
  tablesAt = 0x152698'u32.listed
  tableSize = 0x67B
  countAt = 2'u32
  teamsAt = 8'u32
  lineSize = 0x42
  firstTableAt = 0x51'u32 ## in a competition

func tableStart(number: int): Address = tablesAt + uint32(number * tableSize)

func readTeams*(memory: OriginalMemory; table: int): seq[ClubId] =
  ## The teams of a table, the best one first.
  let start = tableStart(table)
  result = @[]
  for line in 0 ..< int(memory.read(start + countAt, int8)):
    result.add ClubId(memory.read(start + teamsAt + uint32(line * lineSize), int16))

proc writeTeams*(memory: OriginalMemory; table: int; teams: seq[ClubId]) =
  ## Name the teams of a table that has nothing else yet.
  for line, team in teams:
    memory.write(tableStart(table) + teamsAt + uint32(line * lineSize), int16(team))

func findTablePlace*(memory: OriginalMemory; team: ClubId; competition: CompetitionId):
                     Option[tuple[group, place: int]] =
  ## The place of a team in the tables of a competition.
  let start = competition.placeOf.address
  let first = int(memory.read(start + firstTableAt, int8))
  for group in 0 ..< int(memory.read(start + groupsAt, int8)):
    let place = memory.readTeams(first + group).find(team)
    if place >= 0: return some((group, place))
  none(tuple[group, place: int])

# --- Live match ---
# The match that the original plays: changes to it, and how good everybody is at his tasks.
# `fixture_reader.nim` reads the rest.

func numberOf(task: Task): int =
  ## The original's number of a task. It has room for eight roles in each delivery, but uses only
  ## four.
  const (roleCount, usedRoles, firstOther) = (8, 4, 24)
  let i = ord(task)
  if task < dribblePast: i div usedRoles * roleCount + i mod usedRoles else: i + firstOther

func readSkills(record: Record; skills: var TaskSkills; place: var Option[int]) =
  var placeNumber = 0
  record.number 0x4, uint8, placeNumber
  place = if placeNumber > 0: some(placeNumber - 1) else: none(int)
  for task, skill in skills.mpairs: record.number 0x5 + 4 * task.numberOf, int32, skill

proc writeMatch*(memory: OriginalMemory; match: Match) =
  ## Store a match that was changed. The clock and how well players play cannot be.
  var changed = match
  openRecord(memory.place(matchAt, matchSize), matchSize, isWriting = true).exchange(changed)
  for side, team in changed.teams.mpairs:
    for number, appearance in team.appearances.mpairs:
      memory.openAppearance(side, number, isWriting = true).exchange(appearance)

func readSkills*(memory: OriginalMemory; contest: var Contest) =
  ## Read how good everybody is at his tasks.
  for side, team in contest.match.teams:
    for number in team.appearances.low .. team.appearances.high:
      memory.openLevels(side, number, isWriting = false).readSkills(
        contest.skills[side][number], contest.skilledPlaces[side][number])
