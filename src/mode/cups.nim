## A cup from the first draw to the final, by its plan.
##
## The cup itself only draws: who wins a match goes on by the rules for all matches. On the day
## after a round, those who are left are drawn again, with a place kept for who wins a replay.

import std/[options, sequtils]
import ../sim/[british_cups, cup_draws, cup_plans]
import ../ui/[display, match_news]
import arranging, competition_office, cup_entrants, endings, fixture_office, groups,
    league_season, news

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
    office.storeSeeds(cup, entrants[0 ..< firstDivision.len].mapIt(Seed(team: it, group: 1)))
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
  none(tuple[division, line: int])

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
  result = @[]
  if plan.knockoutOrder.len > 0 and round == plan.firstKnockout:
    result = contenders.pairInOrder(random)
    office.storeRandom(random)
    return
  case plan.drawRule
  of byChance, lowerAtHome: result = contenders.drawTies(random)
  of withSeeds:
    let seeds = office.readSeeds(office.game.famous[plan.cup]).mapIt(it.team)
    result = contenders.drawWithSeeds(seeds, if round == seededRound: seeds.len else: 0, random)
  of seededLate:
    const fewestTeams = 16
    if round >= plan.seededFrom and contenders.len >= fewestTeams:
      result = contenders.drawSeedsApart(office.readSeeds(office.game.famous[plan.cup]), random)
    else: result = contenders.drawFreely(random)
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

proc tellAboutDraw(office: CompetitionOffice; display: Display; cup: CompetitionId; tie: Tie) =
  ## Tell the people whose teams were drawn before it is certain who plays.
  let teams = [homeSide: [tie.home.team, tie.home.other], awaySide: [tie.away.team, tie.away.other]]
  for side in teams:
    for team in side:
      if team.isSome: office.fixtures.refresh([team.get])
  display.tell(office.fixtures, cup, office.fixtures.game.tellAboutDraw(cup, teams))

proc draw(office: CompetitionOffice; display: Display; plan: CupPlan; round: int) =
  ## Draw who meets whom, and tell everybody.
  let cup = office.game.famous[plan.cup]
  if plan.areGroupsAt(round):
    office.drawGroups(display, cup, plan.groups.get)
    return
  let ties = office.drawByRule(plan, round)
  if plan.drawRule != asPlanned: office.storeTies(cup, ties)
  for tie in ties:
    if plan.isQuiet: office.arrangeTie(display, cup, round, tie)
    else: office.tellAboutDraw(display, cup, tie)

proc goOn(office: CompetitionOffice; display: Display; plan: CupPlan; round: int) =
  ## Begin the next stage with those who are left, or end the cup.
  let cup = office.game.famous[plan.cup]
  if round >= plan.lastRound:
    office.endDraws(cup)
    return
  if plan.lateRound == some(round): office.expect(cup, office.readEntrants(cup))
  let next = plan.roundAfter(round)
  if plan.areGroupsAt(round):
    office.beginKnockout(cup, next, office.listThrough(cup, plan.knockoutOrder))
  else: office.beginRound(cup, next)
  office.enterTeams(plan, next)
  office.draw(display, plan, next)

proc arrangeTies(office: CompetitionOffice; display: Display; cup: CompetitionId) =
  ## Put the matches into the calendar whose teams are both certain.
  for i, tie in office.readTies(cup):
    if not tie.isReady: continue
    office.arrangeTie(display, cup, office.game.competitions[cup].currentRound, tie)
    office.noteArranged(cup, i)

proc playOn*(office: CompetitionOffice; display: Display; plan: CupPlan) =
  ## What a cup does every day once it is known who takes part.
  let cup = office.game.famous[plan.cup]
  let today = office.game.today.get
  let round = office.game.competitions[cup].currentRound
  if plan.groups.isSome and office.game.competitions[cup].rounds[round].isInGroups:
    office.judgeGroups(display, cup, plan.groups.get, forgetsLast = plan.cup == dutchCup)
  if today.isOn(plan.start.get(seasonStart)):
    office.enterTeams(plan, 0)
    office.draw(display, plan, round)
  elif (if plan.isQuiet: office.findEnding(cup, ord(plan.lateRound == some(round))) == justEnded
        else: office.game.competitions[cup].isDrawDay(round, today)):
    office.goOn(display, plan, round)
  if not plan.isQuiet: office.arrangeTies(display, cup)

proc playCup*(office: CompetitionOffice; display: Display; plan: CupPlan) =
  ## What a domestic cup does every day.
  if office.game.today.get.isOn(seasonStart): office.beginCup(plan)
  office.playOn(display, plan)

proc playLeagueCup*(office: CompetitionOffice; display: Display) =
  ## The same for the English League Cup, whose plan depends on how many clubs play in Europe.
  if office.game.today.get.isOn(seasonStart):
    office.storeLateEntrants(office.findClubsInEurope(england).len)
  office.playCup(display, planLeagueCup(office.countLateEntrants))
