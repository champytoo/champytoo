## Playoffs: they begin when the last of their divisions is over, and end with who goes up or down,
## or is champion.

import std/[options, sequtils]
import ../../sim/calendar
import ../../sim/competitions/[cup_draws, group_stages]
import cups, entrants, groups, organizer, season_outcomes

proc findSpot(organizer: Organizer; seat: Seat): Spot =
  ## The place in a table that a seat stands for.
  let division = organizer.game.famous[seat.division]
  Spot(competition: division, line: seat.findLine(organizer.tableOf(division)))

proc haveEnded(organizer: Organizer; divisions: seq[FamousCompetition]): bool =
  ## Is today the day after the last of them was over?
  let endings = divisions.mapIt(organizer.findEnding(organizer.game.famous[it]))
  stillGoing notin endings and justEnded in endings

proc delayOf(organizer: Organizer; plan: PlayoffPlan; round: int; team: ClubId): int =
  ## By how many days a match is later than the plan says.
  if round != plan.finalRound: return 0
  for later in plan.laterFinals:
    if organizer.game.clubs[team].division == some(organizer.game.famous[later.division]):
      return later.days
  0

proc pairTeams(organizer: Organizer; plan: PlayoffPlan) =
  ## Let each play the next one, first where chance says.
  let cup = organizer.game.famous[plan.cup]
  let round = organizer.game.competitions[cup].currentRound
  let ties = organizer.contendersOf(cup).pairInOrder(organizer.random)
  organizer.keepTies(cup, ties)
  for tie in ties:
    organizer.arrangeTie(cup, round, tie, delay = organizer.delayOf(plan, round, tie.home.team.get))

proc settle(organizer: Organizer; plan: PlayoffPlan) =
  ## Send the winners up, and those down whose place they have won.
  let winners = organizer.tiesOf(organizer.game.famous[plan.cup]).mapIt(it.home.team.get)
  for seat in plan.seats:
    let spot = organizer.findSpot(seat)
    if seat.side == aboveRelegated and organizer.clubAt(spot) notin winners:
      organizer.relegate(spot)
  for name in plan.divisions:
    let division = organizer.game.famous[name]
    let table = organizer.tableOf(division)
    for line in table.goUp ..< table.goUp + table.playToGoUp:
      let spot = Spot(competition: division, line: line)
      if table.lines[line].club in winners:
        organizer.winPromotion(spot)
      else: organizer.losePlayoffs(spot)

proc holdPlayoffs*(organizer: Organizer; plan: PlayoffPlan) =
  ## What playoffs do every day.
  let cup = organizer.game.famous[plan.cup]
  if organizer.game.today.get.isOn(seasonStart):
    organizer.startSeason(cup, @[])
    organizer.planRounds(cup, plan.rounds)
  if organizer.haveEnded(plan.divisions):
    let teams = plan.seats.mapIt(organizer.clubAt(organizer.findSpot(it)))
    for team in teams: organizer.addEntrant(cup, team)
    organizer.enterDraw(cup, teams)
    organizer.pairTeams(plan)
  elif organizer.findEnding(cup) == justEnded:
    if organizer.game.competitions[cup].currentRound == plan.finalRound:
      organizer.settle(plan)
    else:
      organizer.beginRound(cup, plan.finalRound)
      organizer.pairTeams(plan)

proc arrangeDecider(organizer: Organizer; plan: DeciderPlan) =
  ## Let the two play on the next Sunday, the upper one at home.
  let (cup, league) = (organizer.game.famous[plan.cup], organizer.game.famous[plan.league])
  let table = organizer.tableOf(league)
  let line = plan.upperLine(table)
  var date = organizer.game.today.get.dayAfter
  while date.weekday != sunday: date = date.dayAfter
  template rounds: untyped = organizer.game.competitions[cup].rounds
  if rounds.len == 0: # Nobody has planned it, as it is seldom needed.
    rounds.add CompetitionRound(stage: friendlyMatch)
  rounds[0].date = some(date)
  let teams = @[table.lines[line].club, table.lines[line + 1].club]
  for team in teams: organizer.addEntrant(cup, team)
  organizer.enterDraw(cup, teams)
  let contenders = organizer.contendersOf(cup)
  let tie = Tie(home: contenders[0], away: contenders[1])
  organizer.keepTies(cup, @[tie])
  organizer.arrangeTie(cup, 0, tie)

proc settle(organizer: Organizer; plan: DeciderPlan) =
  ## Put the winner above the loser, and draw the consequences.
  let league = organizer.game.famous[plan.league]
  template table: untyped = organizer.tableOf(league)
  let line = plan.upperLine(table)
  let winner = organizer.tiesOf(organizer.game.famous[plan.cup])[0].home.team.get
  if table.lines[line + 1].club == winner:
    swap(table.lines[line], table.lines[line + 1])
  case plan.stake
  of championship:
    organizer.winLeague(Spot(competition: league, line: line))
    organizer.keepHistory(league, table.lines[line].club, table.lines[line + 1].club)
  of safety:
    organizer.relegate(Spot(competition: league, line: line + 1))

proc holdDecider*(organizer: Organizer; plan: DeciderPlan) =
  ## What a match for the title or against relegation does every day.
  let (cup, league) = (organizer.game.famous[plan.cup], organizer.game.famous[plan.league])
  if organizer.game.today.get.isOn(seasonStart): organizer.startSeason(cup, @[])
  if organizer.findEnding(league) == justEnded and plan.isNeeded(organizer.tableOf(league)):
    organizer.arrangeDecider(plan)
  elif organizer.findEnding(cup) == justEnded: organizer.settle(plan)

proc listGroupTeams(organizer: Organizer; plan: GroupPlayoffPlan): seq[ClubId] =
  ## In the Netherlands two clubs that may go down and six that may go up, in Belgium only the best
  ## that have not gone up yet.
  if plan.cup == dutchPlayoffs:
    let first = organizer.orderClubs(netherlands, dutchFirst)
    return first[^3 .. ^2] & organizer.orderClubs(netherlands, dutchSecond)[1 .. 6]
  let table = organizer.tableOf(organizer.game.famous[plan.divisions[0]])
  result = @[]
  for line in table.goUp ..< table.goUp + table.playToGoUp: result.add table.lines[line].club

proc holdGroupPlayoffs*(organizer: Organizer; plan: GroupPlayoffPlan) =
  ## What playoffs in groups do every day. Their end is a matter of the divisions.
  let cup = organizer.game.famous[plan.cup]
  if organizer.game.today.get.isOn(seasonStart):
    organizer.startSeason(cup, @[])
    organizer.prepareGroups(cup, playoffGroup)
  if organizer.haveEnded(plan.divisions):
    let teams = organizer.listGroupTeams(plan)
    for team in teams: organizer.addEntrant(cup, team)
    organizer.planRounds(cup, plan.rounds)
    organizer.enterDraw(cup, teams)
    organizer.drawGroups(cup, playoffGroup)
