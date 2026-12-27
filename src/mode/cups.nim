## A domestic cup from the first draw to the final, by its plan.
##
## The cup itself only draws: who wins a match goes on by the rules for all matches. On the day
## after a round, those who are left are drawn again, with a place kept for who wins a replay.

import std/options
import ../sim/[british_cups, cup_draws, cup_plans]
import ../ui/display
import arranging, competition_office, cup_entrants, endings, fixture_office, groups,
    league_season

proc planRounds*(office: CompetitionOffice; cup: CompetitionId; plans: seq[PlannedRound]) =
  ## Give each round its day.
  template rounds: untyped = office.game.competitions[cup].rounds
  rounds.setLen(plans.len)
  for i, planned in plans:
    let date = if planned.day.isSome: some(planned.day.get.dateFor(office.game.season))
               else: rounds[i].date
    rounds[i] = CompetitionRound(stage: planned.stage, leg: planned.leg, date: date,
                                 afterDraw: planned.afterDraw, limit: planned.limit,
                                 groundRule: planned.groundRule)
  office.storeCompetition(cup)

proc keepDaysFree(office: CompetitionOffice; plan: CupPlan) =
  ## Keep divisions from playing on the days of the cup.
  let rounds = office.game.competitions[office.game.famous[plan.cup]].rounds
  for pause in plan.breaks:
    for round in pause.rounds:
      if rounds[round].date.isNone: continue
      for division in pause.divisions:
        office.reserveDay(rounds[round].date.get, office.game.famous[division], isPause = false)

proc beginCup(office: CompetitionOffice; plan: CupPlan) =
  ## Prepare the season of a cup.
  let cup = office.game.famous[plan.cup]
  let clubs = office.findEntrants(plan)
  office.startSeason(cup, clubs)
  if plan.isFilledUp: office.fillUp(plan, cup, clubs.len)
  if plan.drawRule != asPlanned: office.expect(cup, office.readEntrants(cup))
  let entrants = office.orderEntrants(plan, office.readEntrants(cup))
  office.replaceEntrants(cup, entrants)
  if plan.drawRule == withSeeds:
    let firstDivision = office.orderClubs(plan.country, plan.divisions[0])
    office.storeSeeds(cup, entrants[0 ..< firstDivision.len])
  office.planRounds(cup, plan.rounds)
  office.keepDaysFree(plan)
  if plan.groups.isSome: office.prepareGroups(cup, plan.groups.get)

func isDrawDay(cup: Competition; round: int; today: Date): bool =
  ## Is it the first working day after a round, or after its second leg?
  if round >= cup.rounds.len: return false # after the final
  let last = if cup.rounds[round].leg == firstLeg: round + 1 else: round
  let date = cup.rounds[last].date
  date.isSome and today == date.get.nextWorkingDay

proc enterTeams(office: CompetitionOffice; plan: CupPlan; round: int) =
  ## Let those join who begin in a round.
  let cup = office.game.famous[plan.cup]
  for entry in plan.entries:
    if entry.round == round: office.enterDraw(cup, office.readEntrants(cup)[entry.teams])

proc findRank(office: CompetitionOffice; plan: CupPlan; contender: Contender): Rank =
  let club = contender.team.get
  for i, name in plan.divisions:
    let division = office.game.famous[name]
    if office.game.clubs[club].division != some(division): continue
    for line, standing in office.readTable(division).lines:
      if standing.club == club: return some((division: i, line: line))

proc arrangeTie*(office: CompetitionOffice; display: Display; cup: CompetitionId; round: int;
                 tie: Tie; delay = 0) =
  ## Put a match into the calendar on the day of its round, or so many days later.
  let date = office.game.competitions[cup].rounds[round].date.get.daysLater(delay)
  let teams = [tie.home.team.get, tie.away.team.get]
  office.fixtures.arrange(display, Arrangement(start: date, proposal: Proposal(
    competition: cup, round: round, teams: teams)))

proc drawByRule(office: CompetitionOffice; plan: CupPlan; round: int): seq[Tie] =
  const (seededRound, lastRoundForLower) = (2, 5)
  let contenders = office.readContenders(office.game.famous[plan.cup])
  var random = office.readRandom
  case plan.drawRule
  of byChance, lowerAtHome: result = contenders.drawTies(random)
  of withSeeds:
    let seeds = office.readSeeds(office.game.famous[plan.cup])
    result = contenders.drawWithSeeds(seeds, if round == seededRound: seeds.len else: 0, random)
  of regional:
    let entrants = office.readEntrants(office.game.famous[plan.cup])
    result = contenders.drawRegional(entrants[0 ..< entrants.len div 2], random)
  of asPlanned:
    for pairing in plan.pairings[round]:
      result.add Tie(home: contenders[pairing[0]], away: contenders[pairing[1]])
  office.storeRandom(random)
  if plan.drawRule == lowerAtHome and round <= lastRoundForLower:
    office.refreshClubs
    for tie in result.mitems:
      tie.letLowerPlayAtHome(office.findRank(plan, tie.home), office.findRank(plan, tie.away))

proc draw(office: CompetitionOffice; display: Display; plan: CupPlan; round: int) =
  ## Draw who meets whom, and tell everybody.
  let cup = office.game.famous[plan.cup]
  let ties = office.drawByRule(plan, round)
  if plan.drawRule != asPlanned: office.storeTies(cup, ties)
  for tie in ties:
    if plan.isQuiet: office.arrangeTie(display, cup, round, tie)
    else: office.announce(cup, tie)

proc goOn(office: CompetitionOffice; display: Display; plan: CupPlan; round: int) =
  ## Begin the next stage with those who are left, or end the cup.
  let cup = office.game.famous[plan.cup]
  if round >= plan.lastRound:
    office.endDraws(cup)
    return
  let isAfterGroups = plan.groups.isSome and round == 0
  let next = if isAfterGroups: plan.firstKnockout else: plan.roundAfter(round)
  if isAfterGroups: office.beginKnockout(cup, next, office.listThrough(cup))
  else: office.beginRound(cup, next)
  office.enterTeams(plan, next)
  office.draw(display, plan, next)

proc arrangeTies(office: CompetitionOffice; display: Display; cup: CompetitionId) =
  ## Put the matches into the calendar whose teams are both certain.
  for i, tie in office.readTies(cup):
    if not tie.isReady: continue
    office.arrangeTie(display, cup, office.game.competitions[cup].currentRound, tie)
    office.noteArranged(cup, i)

proc playCup*(office: CompetitionOffice; display: Display; plan: CupPlan) =
  ## What a cup does every day.
  let cup = office.game.famous[plan.cup]
  let today = office.game.today.get
  if today.isOn(seasonStart): office.beginCup(plan)
  let round = office.game.competitions[cup].currentRound
  if plan.groups.isSome and office.game.competitions[cup].rounds[round].isInGroups:
    office.judgeGroups(display, cup, forgetsLast = plan.cup == dutchCup)
  if today.isOn(plan.start.get(seasonStart)):
    office.enterTeams(plan, 0)
    if plan.groups.isSome: office.drawGroups(display, cup, plan.groups.get)
    else: office.draw(display, plan, round)
  elif (if plan.isQuiet: office.findEnding(cup) == justEnded
        else: office.game.competitions[cup].isDrawDay(round, today)):
    office.goOn(display, plan, round)
  if not plan.isQuiet: office.arrangeTies(display, cup)

proc playLeagueCup*(office: CompetitionOffice; display: Display) =
  ## The same for the English League Cup, whose plan depends on how many clubs play in Europe.
  if office.game.today.get.isOn(seasonStart):
    office.storeLateEntrants(office.findClubsInEurope(england).len)
  office.playCup(display, planLeagueCup(office.countLateEntrants))
