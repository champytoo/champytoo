## The competitions that a team is in, for those who want to see where it stands.

import ../games
import competition_ranks, cup_draws

type
  Link* = enum
    ## What binds a team to a competition, the most important first.
    hasTable, hasMatchAhead, isInRound, hadMatch, isEntered
  Links* = set[Link]

func hasInRound*(draw: openArray[Tie]; competition: Competition; club: ClubId): bool =
  ## Is a team in the current round of a cup? `draw` has a line for each team that is left. In
  ## groups each of them is in its own, otherwise the first half has the pairs.
  let number = competition.currentRound
  let round = if number in 0 .. competition.rounds.high: competition.rounds[number]
              else: CompetitionRound(stage: friendlyMatch)
  let count = if round.isInGroups and competition.groups > 0: draw.len else: draw.len div 2
  for tie in draw[0 ..< count]:
    if some(club) in [tie.home.team, tie.home.other, tie.away.team, tie.away.other]: return true
  false

func listEntered*(game: Game; links: List[CompetitionId, Links]; withTable: bool):
                  seq[CompetitionId] =
  ## The competitions that a team is in, or only those where it is in a table. Its league comes
  ## first, then where it still plays, and last where it is out.
  result = @[]
  for link in Link:
    for id in links.ids:
      let isLeague = game.competitions[id].kind == league
      if link in links[id] and (link != hasTable or isLeague) and id notin result and
          (hasTable in links[id] or not withTable) and game.isMajor(id):
        result.add id
