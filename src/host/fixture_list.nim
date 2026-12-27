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

proc search(computer: Computer; date: Date; search: FixtureSearch; direction = forward;
            limit = none(int)): FixtureFound =
  ## Look for a match from a date on, for at most so many days.
  let partial = computer.memory.newPartialGame
  partial.refreshFacts
  let needsTeams = search.withHuman.isSome or search.withNationalTeam.isSome
  search.findNext(date, direction, limit, partial.game,
                  partial.newFixtureReader(computer.memory, needsTeams))

proc search(computer: Computer; team: ClubId; date: Date; search: Search): FixtureFound =
  ## Look for a match of a team from a date on.
  computer.search(date, FixtureSearch(club: some(team), isFriendly: search.isFriendly),
                  if search.isBackward: backward else: forward,
                  if search.answersDays: some(mostDaysAhead) else: none(int))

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

proc hasSeasonMatchLeft*(computer: Computer; today: Date): bool =
  ## Is there any match from today on that is no friendly?
  computer.search(today, FixtureSearch(isFriendly: some(false))).fixture.isSome

proc countDaysToPersonsCountry*(computer: Computer; today: Date): Option[int] =
  ## The days until a national team plays that a person leads, or none if that is too far away.
  let search = FixtureSearch(withNationalTeam: some(true), withHuman: some(true))
  let found = computer.search(today, search, limit = some(mostDaysAhead))
  if found.fixture.isSome: result = some(found.days)

proc hasPersonsMatch*(computer: Computer; date: Date): bool =
  ## Does a team play on a day that a person leads?
  computer.search(date, FixtureSearch(withHuman: some(true)), limit = some(0)).fixture.isSome

proc listCompetitions*(computer: Computer; team: ClubId; withTable: bool): seq[CompetitionId] =
  ## Those that a team is in, the most important one first; all, or only those with a table.
  let count = computer.call(findCompetitions, {eax: int(team), edx: int(competitionsPlace),
                                               ebx: ord(withTable)})
  for i in 0 ..< signExtend(int(count), 8):
    result.add CompetitionId(computer.memory.read(competitionsPlace + uint32(i), uint8))
