## The matches after the season that say who goes up or down, or who is champion.

import cup_plans, tables

type
  Side* = enum
    belowPromoted ## the first place that does not go up by itself, and those after it
    aboveRelegated ## the last place that is safe from going down by itself
  Seat* = object
    ## Who takes part: a place in a table.
    division*: FamousCompetition
    side*: Side
    after*: int ## so many places further down
  LaterMatch* = object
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
  Prize* = enum
    championship, safety
  DeciderPlan* = object
    ## Two clubs that cannot be told apart, and play a single match for it on the next Sunday.
    cup*, league*: FamousCompetition
    prize*: Prize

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
    DeciderPlan(cup: italianChampionshipPlayoff, league: italianFirst, prize: championship),
    DeciderPlan(cup: italianRelegationPlayoff, league: italianFirst, prize: safety),
    DeciderPlan(cup: portugueseChampionshipPlayoff, league: portugueseFirst, prize: championship)]

func findLine*(seat: Seat; table: LeagueTable): int =
  ## The line of a table that belongs to a seat.
  case seat.side
  of belowPromoted: table.goUp + seat.after
  of aboveRelegated: table.lines.len - table.goDown - 1 + seat.after

func upperLine*(plan: DeciderPlan; table: LeagueTable): int =
  ## The better one of the two places that a match is about. The other is the next one.
  case plan.prize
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
