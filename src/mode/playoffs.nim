## Playoffs: they begin when the last of their divisions is over, and end with who goes up or down,
## or is champion.

import std/[options, sequtils]
import ../sim/[calendar, cup_draws, group_stages, playoffs, season_days]
import ../ui/display
import competition_office, cup_entrants, cups, endings, groups, season_outcomes

proc findSpot(office: CompetitionOffice; seat: Seat): Spot =
  ## The place in a table that a seat stands for.
  let division = office.game.famous[seat.division]
  Spot(competition: division, line: seat.findLine(office.readTable(division)))

proc fateAt(office: CompetitionOffice; spot: Spot): Fate =
  office.readTable(spot.competition).lines[spot.line].fate

proc haveEnded(office: CompetitionOffice; divisions: seq[FamousCompetition]): bool =
  ## Is today the day after the last of them was over?
  let endings = divisions.mapIt(office.findEnding(office.game.famous[it]))
  stillGoing notin endings and justEnded in endings

proc delayOf(office: CompetitionOffice; plan: PlayoffPlan; round: int; team: ClubId): int =
  ## By how many days a match is later than the plan says.
  if round != plan.finalRound: return 0
  office.refresh(team)
  for later in plan.laterFinals:
    if office.game.clubs[team].division == some(office.game.famous[later.division]):
      return later.days
  0

proc pairTeams(office: CompetitionOffice; display: Display; plan: PlayoffPlan) =
  ## Let each play the next one, first where chance says.
  let cup = office.game.famous[plan.cup]
  let round = office.game.competitions[cup].currentRound
  var random = office.readRandom
  let ties = office.readContenders(cup).pairInOrder(random)
  office.storeRandom(random)
  office.storeTies(cup, ties)
  for tie in ties:
    office.arrangeTie(display, cup, round, tie,
                      delay = office.delayOf(plan, round, tie.home.team.get))

proc settle(office: CompetitionOffice; display: Display; plan: PlayoffPlan) =
  ## Send the winners up, and those down whose place they have won.
  let winners = office.readTies(office.game.famous[plan.cup]).mapIt(it.home.team.get)
  for seat in plan.seats:
    let spot = office.findSpot(seat)
    if seat.side == aboveRelegated and office.clubAt(spot) notin winners:
      office.relegate(display, spot, office.fateAt(spot))
  for name in plan.divisions:
    let division = office.game.famous[name]
    let table = office.readTable(division)
    for line in table.goUp ..< table.goUp + table.playToGoUp:
      let spot = Spot(competition: division, line: line)
      if table.lines[line].club in winners: office.winPromotion(display, spot, office.fateAt(spot))
      else: office.missPromotion(spot, office.fateAt(spot))

proc holdPlayoffs*(office: CompetitionOffice; display: Display; plan: PlayoffPlan) =
  ## What playoffs do every day.
  let cup = office.game.famous[plan.cup]
  if office.game.today.get.isOn(seasonStart):
    office.startSeason(cup, @[])
    office.planRounds(cup, plan.rounds)
  if office.haveEnded(plan.divisions):
    let teams = plan.seats.mapIt(office.clubAt(office.findSpot(it)))
    for team in teams: office.addEntrant(cup, team)
    office.enterDraw(cup, teams)
    office.pairTeams(display, plan)
  elif office.findEnding(cup) == justEnded:
    if office.game.competitions[cup].currentRound == plan.finalRound: office.settle(display, plan)
    else:
      office.beginRound(cup, plan.finalRound)
      office.pairTeams(display, plan)

proc arrangeDecider(office: CompetitionOffice; display: Display; plan: DeciderPlan) =
  ## Let the two play on the next Sunday, the upper one at home.
  let (cup, league) = (office.game.famous[plan.cup], office.game.famous[plan.league])
  let table = office.readTable(league)
  let line = plan.upperLine(table)
  var date = office.game.today.get.dayAfter
  while date.weekday != sunday: date = date.dayAfter
  template rounds: untyped = office.game.competitions[cup].rounds
  if rounds.len == 0: rounds.setLen(1) # nobody has planned it, as it is seldom needed
  rounds[0].date = some(date)
  office.storeCompetition(cup)
  let teams = @[table.lines[line].club, table.lines[line + 1].club]
  for team in teams: office.addEntrant(cup, team)
  office.enterDraw(cup, teams)
  let contenders = office.readContenders(cup)
  let tie = Tie(home: contenders[0], away: contenders[1])
  office.storeTies(cup, @[tie])
  office.arrangeTie(display, cup, 0, tie)

proc settle(office: CompetitionOffice; display: Display; plan: DeciderPlan) =
  ## Put the winner above the loser, and draw the consequences.
  let league = office.game.famous[plan.league]
  var table = office.readTable(league)
  let line = plan.upperLine(table)
  let winner = office.readTies(office.game.famous[plan.cup])[0].home.team.get
  if table.lines[line + 1].club == winner:
    swap(table.lines[line], table.lines[line + 1])
    office.storeTable(league, 0, table)
  case plan.prize
  of championship:
    office.winLeague(display, Spot(competition: league, line: line), table.lines[line].fate)
    office.keepHistory(league, table.lines[line].club, table.lines[line + 1].club)
  of safety:
    office.relegate(display, Spot(competition: league, line: line + 1), table.lines[line + 1].fate)

proc holdDecider*(office: CompetitionOffice; display: Display; plan: DeciderPlan) =
  ## What a match for the title or against relegation does every day.
  let (cup, league) = (office.game.famous[plan.cup], office.game.famous[plan.league])
  if office.game.today.get.isOn(seasonStart): office.startSeason(cup, @[])
  if office.findEnding(league) == justEnded and plan.isNeeded(office.readTable(league)):
    office.arrangeDecider(display, plan)
  elif office.findEnding(cup) == justEnded: office.settle(display, plan)

proc listGroupTeams(office: CompetitionOffice; plan: GroupPlayoffPlan): seq[ClubId] =
  ## In the Netherlands two clubs that may go down and six that may go up, in Belgium only the best
  ## that have not gone up yet.
  if plan.cup == dutchPlayoffs:
    let first = office.orderClubs(netherlands, dutchFirst)
    return first[^3 .. ^2] & office.orderClubs(netherlands, dutchSecond)[1 .. 6]
  let table = office.readTable(office.game.famous[plan.divisions[0]])
  result = @[]
  for line in table.goUp ..< table.goUp + table.playToGoUp: result.add table.lines[line].club

proc holdGroupPlayoffs*(office: CompetitionOffice; display: Display; plan: GroupPlayoffPlan) =
  ## What playoffs in groups do every day. Their end is a matter of the divisions.
  let cup = office.game.famous[plan.cup]
  if office.game.today.get.isOn(seasonStart):
    office.startSeason(cup, @[])
    office.prepareGroups(cup, playoffGroup)
  if office.haveEnded(plan.divisions):
    let teams = office.listGroupTeams(plan)
    for team in teams: office.addEntrant(cup, team)
    office.planRounds(cup, plan.rounds)
    office.enterDraw(cup, teams)
    office.drawGroups(display, cup, playoffGroup)
