## Who can play in the match that a world is about to hold.

import std/options
import play/matches/[match_show, world_stage]
import sim/matches/[contests, obstacles]
import sim/teams/squads
import sim/transfers/foreigners
import world/[match_in_progress, worlds]

proc listAble*(world: World; team: ClubId): seq[PlayerId] =
  ## All of a team who can play now, but not more foreigners than are allowed.
  result = @[]
  world.withContest(world.newWorldStage(MatchShow()), {}, contest):
    let side = contest.match.findSide(team).get
    var foreigners = contest.game.competitions[contest.match.competition.get].foreigners
    for id in contest.game.clubs[team].squadPlayers:
      if contest.findObstacle(side, id).isSome: continue
      if contest.game.isForeigner(contest.game.players[id], team):
        dec foreigners
        if foreigners < 0: continue
      result.add id
