## Groups and playoffs: matches in small rounds that say who goes on.

import ../matches/matches
import cup_plans, league_plans, standings, tables

# --- Group stages ---
# Groups of a few teams, of whom the first go on: who plays when, and what a table makes certain.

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
  ## How many teams go on. If one of them was expected to be among so many, that is no surprise.
  ## In the qualifiers for the World Cup fewer count for those who win their groups than for the
  ## others.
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

# --- Playoffs ---
# The matches after the season that say who goes up or down, or who is champion.

type
  Side* = enum
    belowPromoted ## the first place that does not go up by itself, and those after it
    aboveRelegated ## the last place that is safe from going down by itself
  Seat* = object
    ## Who takes part: a place in a table.
    division*: FamousCompetition
    side*: Side
    after*: int ## so many places further down
  LaterMatch = object
    ## A final that is some days after those of the other divisions.
    division*: FamousCompetition
    days*: int
  PlayoffPlan* = object
    ## Clubs that play for a place in the division above, when all their divisions are over.
    cup*: FamousCompetition
    seats*: seq[Seat] ## each plays the one after it
    rounds*: seq[PlannedRound]
    finalRound*: int
    laterFinals*: seq[LaterMatch]
  Stake* = enum
    ## What a single match is about.
    championship, safety
  DeciderPlan* = object
    ## Two clubs that cannot be told apart, and play a single match for it on the next Sunday.
    cup*, league*: FamousCompetition
    stake*: Stake

func seatsBelow(division: FamousCompetition): seq[Seat] =
  ## The first of the four plays the last, and the two in between each other.
  result = @[]
  for after in [0, 3, 1, 2]:
    result.add Seat(division: division, side: belowPromoted, after: after)

const
  englishPlayoffPlan* = PlayoffPlan(
    cup: englishPlayoffs, finalRound: 2,
    seats: englishFirst.seatsBelow & englishSecond.seatsBelow & englishThird.seatsBelow,
    laterFinals: @[LaterMatch(division: englishFirst, days: 2),
                   LaterMatch(division: englishSecond, days: 1)],
    rounds: @[planned(semiFinal, 8, 5, noDecider, 1, firstLeg),
              planned(semiFinal, 12, 5, awayGoalsAndExtraTime, 2, secondLeg),
              planned(final, 22, 5, extraTimeAndPenalties, 0, singleMatch, inNationalStadium)])
  scottishPlayoffPlan* = PlayoffPlan(
    cup: scottishPlayoffs, finalRound: 0,
    seats: @[Seat(division: scottishPremier, side: aboveRelegated),
             Seat(division: scottishFirst, side: belowPromoted)],
    rounds: @[planned(final, 13, 5, noDecider, 1, firstLeg),
              planned(final, 20, 5, awayGoalsAndExtraTime, 0, secondLeg)])
  deciderPlans* = [
    DeciderPlan(cup: italianChampionshipPlayoff, league: italianFirst, stake: championship),
    DeciderPlan(cup: italianRelegationPlayoff, league: italianFirst, stake: safety),
    DeciderPlan(cup: portugueseChampionshipPlayoff, league: portugueseFirst, stake: championship)]

func findLine*(seat: Seat; table: LeagueTable): int =
  ## The line of a table that belongs to a seat.
  case seat.side
  of belowPromoted: table.goUp + seat.after
  of aboveRelegated: table.lines.len - table.goDown - 1 + seat.after

func upperLine*(plan: DeciderPlan; table: LeagueTable): int =
  ## The better one of the two places that a match is about. The other is the next one.
  case plan.stake
  of championship: 0
  of safety: table.lines.len - table.goDown - 1

func isNeeded*(plan: DeciderPlan; table: LeagueTable): bool =
  ## Do two clubs still have to play for it?
  let line = plan.upperLine(table)
  table.lines[line].fate == inPlayoffs and table.lines[line + 1].fate == inPlayoffs

func divisions*(plan: PlayoffPlan): seq[FamousCompetition] =
  ## All divisions that have to be over before.
  result = @[]
  for seat in plan.seats:
    if seat.division notin result: result.add seat.division
