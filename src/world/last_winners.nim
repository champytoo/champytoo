## Who won the last leagues and cups if the database has other clubs than the real ones. The first
## season cannot begin without: the winners play for the super cups, and in Europe.

import std/[algorithm, options, sequtils]
import ../sim/teams
import ../sim/competitions/[competition_ranks, european_cups]
import worlds

func rankClubs(game: Game; country: Country): seq[ClubId] =
  ## The clubs of the best division, by their places in the last season.
  let division = game.famous[topDivisions[country]]
  var places: seq[tuple[place: int; id: ClubId]]
  for id, club in game.clubs:
    if club.division == some(division): places.add (int(club.lastPosition), id)
  places.sortedByIt(it.place).mapIt(it.id)

func isClub(game: Game; id: Option[ClubId]): bool =
  id.isSome and game.isReal(id.get) and not game.isNational(id.get)

func rankInEurope(game: Game): seq[ClubId] =
  var fames: seq[tuple[reputation: int; id: ClubId]]
  for id, club in game.clubs:
    if game.isClub(some(id)) and club.nation.isSome and not club.isReserveTeam and
        game.clubs[club.nation.get].continent == some(europe):
      fames.add (int(club.reputation), id)
  fames.sortedByIt(-it.reputation).mapIt(it.id)

proc award(world: World; names: openArray[FamousCompetition]; ranking: seq[ClubId]) =
  ## Let two others of the best have played each last final whose winner or loser is not there. Such
  ## a name can also be taken for a country's: Roma, without a club of that name, for Romania.
  for i, name in names:
    template finals: untyped = world.campaigns[world.game.famous[name]].finals
    if finals.len == 0 or world.game.isClub(finals[0].winner) and
        world.game.isClub(finals[0].runnerUp): continue
    if ranking.len < 2 * i + 2: return
    finals[0].winner = some(ranking[2 * i])
    finals[0].runnerUp = some(ranking[2 * i + 1])

proc awardLastTitles*(world: World) =
  template game: untyped = world.game
  for country, league in game.leagues:
    if not league.isPlayed: continue
    var names = @[topDivisions[country], nationalCups[country]]
    let leagueCup = leagueCupFor(country, firstGameSeason)
    if leagueCup.isSome: names.add leagueCup.get
    world.award(names, game.rankClubs(country))
  world.award([championsLeague, cupWinnersCup, uefaCup], game.rankInEurope)
