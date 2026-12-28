## What a match needs to know once a manager has chosen a team, or changed it.

import std/options
import ../lists
import ../matches/[contests, team_spirit]
import duties

func lineupOf(contest: Contest; side: MatchSide): Lineup =
  newLineup(contest.clubOf(side), contest.lastShirt - lineupSize, contest.team(side).appearances)

func ensureCaptain*(contest: var Contest; side: MatchSide;
                    mustBeChosen = false): Option[PlayerId] =
  ## Make the best of those who play captain if whoever was it does not, or if nobody chose him and
  ## somebody should have. Returns him if that was necessary.
  var lineup = contest.lineupOf(side)
  let captain = lineup.club.captain
  if captain in 1 .. lineup.shirtsInUse and lineup.plays(captain) and
      (lineup.club.isCaptainChosen or not mustBeChosen): return
  contest.game.chooseCaptain(contest.team(side).club.get, lineup, contest.random,
                             strangersAtHome in contest.mistakes)
  contest.clubOf(side) = lineup.club
  lineup.club.shirts[lineup.club.captain].wearer

func judgeChange*(contest: var Contest; side: MatchSide) =
  ## Work out how strong a team is now, and how hard both try.
  contest.judgeTeam(side)
  contest.judgeSkills(side)
  contest.judgeEfforts
