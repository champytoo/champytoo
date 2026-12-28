## The matches of the season, and the competitions that a team is in, as the original finds them.

import std/options
import original_saves/[fixture_reader, league_table_reader, original_memory]
import sim/[calendar, days_ahead, entered_competitions, fixtures, games]
import computer, fixtures_bridge, live_draws, partial_game, table_places

proc findNextMatch*(computer: Computer; team: ClubId; today: Date): Option[Fixture] =
  ## The first match of a team from today on.
  let partial = computer.memory.newPartialGame
  partial.refreshFacts
  let search = FixtureSearch(club: some(team))
  search.findNext(today, forward, none(int), partial.game,
                  partial.newFixtureReader(computer.memory, needsTeams = false)).fixture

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
