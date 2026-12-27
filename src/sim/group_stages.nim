## Groups of a few teams, of whom the first go on: who plays when, and what a table makes certain.

import cup_plans, league_verdicts, matches, round_robin, tables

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
  if plan.size == 3:
    for round in 0 ..< plan.size:
      result.add GroupMatch(round: round, lines: [round, (round + 1) mod plan.size])
    return
  for i, lines in listMatches(plan.size, plan.matches div (plan.size - 1)):
    result.add GroupMatch(round: i div (plan.size div 2), lines: lines)

func judgeGroup*(table: LeagueTable): seq[Verdict] =
  ## Who is certain to go on, and who to be out.
  for line in 0 ..< table.goUp:
    if not table.canBeCaught(line, table.goUp ..< table.lines.len):
      result.add Verdict(kind: winsPromotion, line: line)
  result.add table.judgeBottom(cannotGoUp, table.goUp)
