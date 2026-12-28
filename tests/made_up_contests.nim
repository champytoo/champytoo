## A match between two clubs of an invented game, for rules that need one.

import std/[options, sequtils]
import io/official_files
import sim/matches/[contests, course, crowds, match_ratings]
import sim/teams/[selection, team_sheets]
import world/[creation, worlds]
import invented_files

proc newWorld*(): World =
  ## A new game with the leagues of England.
  create(NewWorld(leagues: {england}, random: Random(state: 1997),
                  readOfficial: openOfficial(inventedFolder)))

proc newContest*(mistakes: set[OldMistake]; luck = 1): Contest =
  ## The first two clubs of the Premier League, whose managers have named their teams.
  let world = newWorld()
  let league = world.game.famous[englishPremier]
  let clubs = toSeq(world.game.clubs.ids).filterIt(world.game.clubs[it].division == some(league))
  result = Contest(game: move(world.game), stage: Stage(), mistakes: mistakes,
                   random: Random(state: uint32(luck)))
  result.match = Match(competition: some(league), venue: clubs[0])
  for side in MatchSide:
    result.match.teams[side].club = some(clubs[ord(side)])
    result.clubOf(side).matchPhase = beforeMatch
    doAssert result.nameTeam(side, play)
  result.fillGround
  for side in MatchSide: result.prepare(side)

proc playToEnd*(contest: var Contest) =
  ## Play it to the end.
  contest.playMatch
  contest.rateEverybody(isFinal = true)
