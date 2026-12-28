## What the calendar of a world says about a team: its matches, and the competitions that it is in.

import std/options
import ../sim/games
import ../sim/competitions/[entered_competitions, fixtures]
import bookkeeping, worlds

const soon = 2 ## days

func findMatch(world: World; search: FixtureSearch; start: Date; direction = forward;
               mostDays = none(int)): Option[Fixture] =
  search.findNext(start, direction, mostDays, world.game, world.fixturesOn).fixture

func findNextMatch*(world: World; team: ClubId; today: Date): Option[Fixture] =
  ## The first match of a team from today on.
  world.findMatch(FixtureSearch(club: some(team)), today)

func findEarlierMatch*(world: World; team: ClubId; date: Date): Option[Fixture] =
  ## The last match of a team up to a date.
  world.findMatch(FixtureSearch(club: some(team)), date, backward)

func isCountryPlayingSoon*(world: World; team: ClubId; today: Date): bool =
  ## Does a national team play a friendly in the next days? The original looks for no other match.
  world.findMatch(FixtureSearch(club: some(team), isFriendly: some(true)), today,
                  mostDays = some(soon)).isSome

func findLinks(world: World; team: ClubId): List[CompetitionId, Links] =
  ## What a team has to do with each competition.
  template game: untyped = world.game
  result.items.setLen(game.competitions.len)
  for (direction, link) in {forward: hasMatchAhead, backward: hadMatch}:
    for match in FixtureSearch(club: some(team)).listAll(game.today.get, direction, game,
                                                        world.fixturesOn):
      for id in game.partsWith(match.competition): result[id].incl link
  for number, links in result.items.mpairs:
    let id = CompetitionId(number)
    let campaign {.cursor.} = world.campaigns[id]
    if campaign.findPlace(team).isSome: links.incl hasTable
    if campaign.hasInRound(team, game.competitions[id]): links.incl isInRound
    if team in campaign.entrants: links.incl isEntered

func listCompetitions*(world: World; team: ClubId; withTable: bool): seq[CompetitionId] =
  ## Those that a team is in, the most important one first; all, or only those with a table.
  world.game.listEntered(world.findLinks(team), withTable)
