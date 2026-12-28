## The matches of the season, and the competitions that a team is in, as the original finds them.

import std/options
import original_saves/[fixture_reader, league_table_reader, original_memory]
import sim/[calendar, days_ahead, entered_competitions, fixtures, games]
import computer, fixtures_bridge, live_draws, partial_game, table_places

type
  Search = object
    ## How to go through the days.
    isBackward: bool
    isFriendly: Option[bool] ## none for any match
    answersDays: bool ## how many days away it is, if that is not too far

const soon = 2 ## days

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
  if found.fixture.isSome: some(found.days) else: none(int)

proc countDaysToSeason*(computer: Computer; team: ClubId; today: Date): Option[int] =
  ## The days until the next match of a team that is no friendly, or none if there is none.
  let match = computer.findFixture(team, today, Search(isFriendly: some(false)))
  if match.isNone: none(int) else: some(today.daysUntil(match.get.date))

proc isCountryPlayingSoon*(computer: Computer; team: ClubId; today: Date): bool =
  ## Does a national team play a friendly in the next days? The original looks for no other match.
  let found = computer.search(team, today, Search(isFriendly: some(true), answersDays: true))
  found.fixture.isSome and found.days <= soon

template lookAhead(computer: Computer; needsTeams: bool; question: untyped): untyped =
  ## Ask a rule about the calendar of the `game`, which it finds with `fixturesOn`.
  let partial = computer.memory.newPartialGame
  partial.refreshFacts
  let fixturesOn {.inject.} = partial.newFixtureReader(computer.memory, needsTeams)
  template game: untyped {.inject.} = partial.game
  question

proc hasSeasonMatchLeft*(computer: Computer; today: Date): bool =
  computer.lookAhead(needsTeams = false): game.hasSeasonMatchLeft(today, fixturesOn)

proc countDaysToPersonsCountry*(computer: Computer; today: Date): Option[int] =
  computer.lookAhead(needsTeams = true): game.countDaysToPersonsCountry(today, fixturesOn)

proc hasPersonsMatch*(computer: Computer; date: Date): bool =
  computer.lookAhead(needsTeams = true): game.hasPersonsMatch(date, fixturesOn)

proc findLinks(memory: OriginalMemory; game: Game; team: ClubId): List[CompetitionId, Links] =
  ## What a team has to do with each competition.
  result.items.setLen(game.competitions.len)
  for (direction, link) in {forward: hasMatchAhead, backward: hadMatch}:
    for match in FixtureSearch(club: some(team)).listAll(game.today.get, direction, game,
        proc (date: Date; club: Option[ClubId]): seq[Fixture] = memory.readFixtures(date, club)):
      for id in game.partsWith(match.competition): result[id].incl link
  for id, links in result.items.mpairs:
    let competition = CompetitionId(id)
    if memory.findTablePlace(team, competition).isSome: links.incl hasTable
    if memory.isInRound(team, competition): links.incl isInRound
    if team in memory.readEntrants(competition): links.incl isEntered

proc listCompetitions*(computer: Computer; team: ClubId; withTable: bool): seq[CompetitionId] =
  ## Those that a team is in, the most important one first; all, or only those with a table.
  let partial = computer.memory.newPartialGame
  partial.refreshFacts
  partial.refreshCompetitions
  partial.game.listEntered(computer.memory.findLinks(partial.game, team), withTable)
