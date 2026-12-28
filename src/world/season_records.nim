## What players have done this season, looked up in their careers.

import ../sim/competitions/best_players
import bookkeeping, worlds

func readLeagueSeasons(world: World; league: CompetitionId): seq[PlayerSeason] =
  ## What everybody has done in a league, for whichever of its clubs. The season of a player at the
  ## present club is counted anew.
  let teams = world.campaigns[league].entrants
  result = @[]
  for id in world.game.players.ids:
    if world.playerAnnals[id].eligibilities[int(league)] == isFree: continue
    let career = world.careerNow(id)
    result.add (id, career.sumSeason(world.game.season, teams))
    template player: untyped = world.game.players[id]
    player.season = career.sumSeason(world.game.season, [player.playsFor])

func readSeasons*(world: World; competition: CompetitionId): seq[PlayerSeason] =
  ## What everybody has done in a competition.
  let kind = world.game.competitions[competition].kind
  if kind == league: world.readLeagueSeasons(competition)
  else: world.game.listOutsideLeagues(kind)

func countTooFew*(world: World; competition: CompetitionId): int =
  ## So many games are too few there for an average rating.
  let tables = world.campaigns[competition].tables
  let leaderGames = if tables.len == 0 or tables[0].lines.len == 0: 0
                    else: world.game.clubs[tables[0].lines[0].club].matchesPlayed
  tooFewGames(world.game.competitions[competition].kind, leaderGames)
