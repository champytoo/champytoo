## The matches of the season, and the competitions that a team is in, as the original finds them.

import std/options
import ../sim/[calendar, lists, matches]
import computer, guest_memory, layout, processor

type
  MatchKind = enum
    ## The kinds of match that somebody looks for, as the original numbers them.
    anyKind = -1, seriousKind = 0, countryKind = 1
  Search = object
    ## How to go through the days.
    isBackward: bool
    kind: MatchKind = anyKind
    answersDays: bool ## how many days away it is, instead of its number on that day

const
  findMatch = 0x40FDC'u32
  findCompetitions = 0x33B48'u32
  anything = -1
  soon = 2 ## days
  firstYear = 1900
  # Places for what the routines return.
  dayPlace = textPlace
  monthPlace = textPlace + 1
  yearPlace = textPlace + 2
  competitionsPlace = textPlace + 0x10

  dayNumbers = 0x1F3AA0'u32.listed ## for each date, where its matches are
  dayNumbersSize = 0x1A
  dayStart = 0x97F6A4'u32.listed
  daySize = 0x695
  matchSize = 14
  reportAt = 11'u32

func signExtend(number, bits: int): int =
  ## A number in its lowest bits, of which the highest is the sign.
  let rest = number and ((1 shl bits) - 1)
  if rest >= 1 shl (bits - 1): rest - (1 shl bits) else: rest

func readFixture(memory: GuestMemory; date: Date; index: int): Fixture =
  ## The match with a number among those of a day. Some bits of its numbers mean something else.
  let day = memory.read(dayNumbers + uint32(date.day * dayNumbersSize + 2 * date.month), int16)
  let start = dayStart + uint32(int(day) * daySize + index * matchSize)
  func readBits(offset: uint32; T: typedesc; bits: int): int =
    signExtend(int(memory.read(start + offset, T)), bits)
  let report = readBits(reportAt, uint16, 14)
  Fixture(date: date, competition: CompetitionId(readBits(0, uint8, 7)),
          round: readBits(1, uint8, 7),
          teams: [ClubId(memory.read(start + 2, uint16) and 0xFFF),
                  ClubId(memory.read(start + 4, uint16) and 0xFFF)],
          report: if report != 0: some(report) else: none(int))

proc search(computer: Computer; team: ClubId; date: Date; search: Search): int =
  ## Look for a match of a team from a date on. Returns what the original does: less than 0 if there
  ## is none. The date of the match is left in its place.
  let memory = computer.memory
  memory.write(dayPlace, uint8(date.day))
  memory.write(monthPlace, uint8(date.month))
  memory.write(yearPlace, uint8(date.year - firstYear))
  let found = computer.call(findMatch, {eax: int(dayPlace), edx: int(monthPlace),
                                        ebx: int(yearPlace), ecx: int(team)},
                            anything, anything, ord(search.kind), anything, anything,
                            if search.isBackward: -1 else: 1, ord(search.answersDays))
  signExtend(int(found), 16)

proc findFixture(computer: Computer; team: ClubId; date: Date; search: Search): Option[Fixture] =
  let index = computer.search(team, date, search)
  if index < 0: return none(Fixture)
  template read(place: Address): int = int(computer.memory.read(place, uint8))
  let found = Date(day: read(dayPlace), month: read(monthPlace), year: firstYear + read(yearPlace))
  some(computer.memory.readFixture(found, index))

proc findNextMatch*(computer: Computer; team: ClubId; today: Date): Option[Fixture] =
  ## The first match of a team from today on.
  computer.findFixture(team, today, Search())

proc findEarlierMatch*(computer: Computer; team: ClubId; date: Date): Option[Fixture] =
  ## The last match of a team up to a date.
  computer.findFixture(team, date, Search(isBackward: true))

proc countDaysToMatch*(computer: Computer; team: ClubId; today: Date): Option[int] =
  ## The days until the next match of a team, or none if that is too far away.
  let days = computer.search(team, today, Search(answersDays: true))
  if days < 0: none(int) else: some(days)

proc countDaysToSeason*(computer: Computer; team: ClubId; today: Date): Option[int] =
  ## The days until the next match of a team that is no friendly, or none if there is none.
  let match = computer.findFixture(team, today, Search(kind: seriousKind))
  if match.isNone: none(int) else: some(today.daysUntil(match.get.date))

proc isCountryPlayingSoon*(computer: Computer; team: ClubId; today: Date): bool =
  ## Does a national team play in the next days?
  computer.search(team, today, Search(kind: countryKind, answersDays: true)) in 0 .. soon

proc listCompetitions*(computer: Computer; team: ClubId; withTable: bool): seq[CompetitionId] =
  ## Those that a team is in, the most important one first; all, or only those with a table.
  let count = computer.call(findCompetitions, {eax: int(team), edx: int(competitionsPlace),
                                               ebx: ord(withTable)})
  for i in 0 ..< signExtend(int(count), 8):
    result.add CompetitionId(computer.memory.read(competitionsPlace + uint32(i), uint8))
