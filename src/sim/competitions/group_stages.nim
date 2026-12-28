## Groups of a few teams, of whom the first go on: who plays when, and what a table makes certain.

import ../matches/matches
import cup_plans, league_verdicts, round_robin, tables

type
  GroupPlayoffPlan* = object
    ## Playoffs after the season in which clubs play in groups.
    cup*: FamousCompetition
    divisions*: seq[FamousCompetition] ## that have to be over before
    rounds*: seq[PlannedRound]
  GroupMatch* = object
    round*: int
    lines*: array[MatchSide, int] ## of the table

const
  playoffGroup* = GroupPlan(size: 4, matches: 6, through: 1)

const
  dutchPlayoffPlan* = GroupPlayoffPlan(
    cup: dutchPlayoffs, divisions: @[dutchFirst, dutchSecond],
    rounds: plannedGroups([on(20, 5), on(24, 5), on(28, 5), on(1, 6), on(5, 6), on(9, 6)]))
  belgianPlayoffPlan* = GroupPlayoffPlan(
    cup: belgianPlayoffs, divisions: @[belgianSecond],
    rounds: plannedGroups([on(20, 5), on(24, 5), on(28, 5), on(1, 6), on(6, 6), on(10, 6)]))

func listGroupMatches*(plan: GroupPlan): seq[GroupMatch] =
  ## The matches in each group. Of three teams, one always waits.
  result = @[]
  if plan.size == 3:
    for round in 0 ..< plan.size:
      result.add GroupMatch(round: plan.firstRound + round,
                            lines: [round, (round + 1) mod plan.size])
    return
  for i, lines in listMatches(plan.size, plan.matches div (plan.size - 1)):
    result.add GroupMatch(round: plan.firstRound + i div (plan.size div 2), lines: lines)

func judgeGroup*(table: LeagueTable; plan: GroupPlan): seq[Verdict] =
  ## Who is certain to go on, and who to be out, whatever happens in other groups.
  const second = 1
  let (safe, lost) = case plan.seconds
    of likeFirst: (table.goUp, table.goUp)
    of bestGoOn, worstGoOut, bestGoesOn: (second, second + 1)
  for line in 0 ..< safe:
    if not table.canBeCaught(line, safe ..< table.lines.len):
      result.add Verdict(kind: winsPromotion, line: line)
  result.add table.judgeBottom(cannotGoUp, lost)

func countPlaces*(plan: GroupPlan; groups: int; isForFirst: bool): int =
  ## Who should have been among so many is no surprise if they go on. In the qualifiers for the
  ## World Cup less is expected of those who win their groups than of the others.
  const (places, placesOfFirst) = (14, 12)
  case plan.seconds
  of likeFirst: groups * plan.through
  of bestGoOn: groups + plan.secondsCounted
  of worstGoOut: 2 * groups - plan.secondsCounted
  of bestGoesOn: (if isForFirst: placesOfFirst else: places)

func findExtremes*(teams: openArray[Standing]; plan: GroupPlan; countsDifference: bool): seq[int] =
  ## The best teams of several groups, or the worst, as places in the list. Of equal ones it is the
  ## first.
  func isMoreSo(one, other: Standing): bool =
    if plan.seconds == worstGoOut: other.isBetter(one, countsDifference)
    else: one.isBetter(other, countsDifference)
  result = @[]
  while result.len < plan.secondsCounted:
    var found = -1
    for i, team in teams:
      if i notin result and (found < 0 or team.isMoreSo(teams[found])): found = i
    result.add found

func levelAt*(plan: GroupPlan; group, line, groups, seeds: int): int =
  ## Whom the draw looks for: seeds of this level, or those who are none if it is 0.
  case plan.draw
  of anywhere, byHalves: 0
  of seedsApart: ord(line * groups + group < seeds)
  of byStrength: line + 1
