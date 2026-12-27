## The matches of the season, and the competitions that a team is in, as the original finds them.

import std/options
import ../sim/[calendar, fixtures, lists]
import computer, fixtures_bridge, guest_memory, layout, partial_game, processor

type
  Search = object
    ## How to go through the days.
    isBackward: bool
    isFriendly: Option[bool] ## none for any match
    answersDays: bool ## how many days away it is, if that is not too far

const
  findCompetitions = 0x33B48'u32
  soon = 2 ## days
  competitionsPlace = textPlace + 0x10

func signExtend(number, bits: int): int =
  ## A number in its lowest bits, of which the highest is the sign.
  let rest = number and ((1 shl bits) - 1)
  if rest >= 1 shl (bits - 1): rest - (1 shl bits) else: rest

proc search(computer: Computer; team: ClubId; date: Date; search: Search): FixtureFound =
  ## Look for a match of a team from a date on.
  let partial = computer.memory.newPartialGame
  let limit = if search.answersDays: some(mostDaysAhead) else: none(int)
  partial.refreshFacts
  FixtureSearch(club: some(team), isFriendly: search.isFriendly).findNext(
    date, (if search.isBackward: backward else: forward), limit, partial.game,
    partial.newFixtureReader(computer.memory, needsTeams = false))

proc findFixture(computer: Computer; team: ClubId; date: Date; search: Search): Option[Fixture] =
  computer.search(team, date, search).fixture

proc findNextMatch*(computer: Computer; team: ClubId; today: Date): Option[Fixture] =
  ## The first match of a team from today on.
  computer.findFixture(team, today, Search())

proc findEarlierMatch*(computer: Computer; team: ClubId; date: Date): Option[Fixture] =
  ## The last match of a team up to a date.
  computer.findFixture(team, date, Search(isBackward: true))

proc countDaysToMatch*(computer: Computer; team: ClubId; today: Date): Option[int] =
  ## The days until the next match of a team, or none if that is too far away.
  let found = computer.search(team, today, Search(answersDays: true))
  if found.fixture.isSome: result = some(found.days)

proc countDaysToSeason*(computer: Computer; team: ClubId; today: Date): Option[int] =
  ## The days until the next match of a team that is no friendly, or none if there is none.
  let match = computer.findFixture(team, today, Search(isFriendly: some(false)))
  if match.isNone: none(int) else: some(today.daysUntil(match.get.date))

proc isCountryPlayingSoon*(computer: Computer; team: ClubId; today: Date): bool =
  ## Does a national team play a friendly in the next days? The original looks for no other match.
  let found = computer.search(team, today, Search(isFriendly: some(true), answersDays: true))
  found.fixture.isSome and found.days <= soon

proc listCompetitions*(computer: Computer; team: ClubId; withTable: bool): seq[CompetitionId] =
  ## Those that a team is in, the most important one first; all, or only those with a table.
  let count = computer.call(findCompetitions, {eax: int(team), edx: int(competitionsPlace),
                                               ebx: ord(withTable)})
  for i in 0 ..< signExtend(int(count), 8):
    result.add CompetitionId(computer.memory.read(competitionsPlace + uint32(i), uint8))
