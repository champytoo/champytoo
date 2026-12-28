## The order in which the matches of a day are listed.

import std/[algorithm, options]
import ../games
import ../matches/matches
import competition_ranks

type FindGroup* = proc (team: ClubId; competition: CompetitionId): Option[int]
    {.noSideEffect, gcsafe.}
  ## The number of the table that a team is in.

func findSection(game: Game; fixture: Fixture; findGroup: FindGroup): int =
  ## What keeps matches of the same round apart: the division of a playoff, or the group of a cup.
  ## Leagues with groups, such as the Dutch playoffs for promotion, are not kept apart.
  let id = fixture.competition
  let home = fixture.teams[homeSide]
  if game.competitions[id].kind == league: 0
  elif game.isPlayoff(id, fixture.round) and game.competitions[id].kind == domesticCup:
    if game.clubs[home].division.isSome: int(game.clubs[home].division.get) else: -1
  elif game.isInTable(id, fixture.round): findGroup(home, id).get(-1)
  else: 0

func sortFixtures*(game: Game; fixtures: seq[Fixture]; findGroup: FindGroup): seq[int] =
  ## The places of the matches in their new order: by competition, round, group and name.
  type Key = tuple[competition, round, section: int; name: string]
  var keys: seq[tuple[key: Key; place: int]]
  for place, fixture in fixtures:
    keys.add ((int(fixture.competition), fixture.round, game.findSection(fixture, findGroup),
               game.clubs[fixture.teams[homeSide]].englishShortName), place)
  keys.sort
  result = @[]
  for entry in keys: result.add entry.place
