## A domestic cup from the first draw to the final, by its plan.
##
## The cup itself only draws: who wins a match goes on by the rules for all matches. On the day
## after a round, those who are left are drawn again, with a place kept for who wins a replay.

import std/options
import ../sim/[cup_draws, cup_plans]
import ../ui/display
import arranging, competition_office, fixture_office, league_season

proc findEntrants(office: CompetitionOffice; plan: CupPlan) =
  ## Note who takes part: the clubs of the divisions, and others from below them.
  const extraLuck = 2
  let cup = office.game.famous[plan.cup]
  var clubs: seq[ClubId]
  for name in plan.divisions:
    let division = office.game.famous[name]
    clubs.add office.game.orderByLastSeason(office.findClubs(plan.country, division), division)
  clubs.setLen(min(clubs.len, plan.teams))
  office.startSeason(cup, clubs)
  if not plan.isFilledUp: return
  let nation = office.game.leagues[plan.country].nations[0]
  let below = office.game.competitions[office.game.famous[plan.divisions[^1]]].divisionBelow
  for _ in clubs.len ..< plan.teams:
    office.addEntrant(cup, office.findPromoted(nation, below, cup, extraLuck))

proc planRounds(office: CompetitionOffice; plan: CupPlan) =
  ## Give each round its day, on which some divisions do not play.
  let cup = office.game.famous[plan.cup]
  template rounds: untyped = office.game.competitions[cup].rounds
  rounds.setLen(plan.rounds.len)
  for i, planned in plan.rounds:
    let date = if planned.day.isSome: some(planned.day.get.dateFor(office.game.season))
               else: rounds[i].date
    rounds[i] = CompetitionRound(stage: planned.stage, leg: planned.leg, date: date,
                                 afterDraw: planned.afterDraw, limit: planned.limit,
                                 groundRule: planned.groundRule)
  office.storeCompetition(cup)
  for pause in plan.breaks:
    for round in pause.rounds:
      if rounds[round].date.isNone: continue
      for division in pause.divisions:
        office.reserveDay(rounds[round].date.get, office.game.famous[division], isPause = false)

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

proc draw(office: CompetitionOffice; plan: CupPlan; round: int) =
  ## Draw who meets whom, and tell everybody.
  const lastRoundForLower = 5
  let cup = office.game.famous[plan.cup]
  var random = office.readRandom
  var ties = office.readContenders(cup).drawTies(random)
  office.storeRandom(random)
  if plan.drawRule == lowerAtHome and round <= lastRoundForLower:
    office.refreshClubs
    for tie in ties.mitems:
      tie.letLowerPlayAtHome(office.findRank(plan, tie.home), office.findRank(plan, tie.away))
  office.storeTies(cup, ties)
  for tie in ties: office.announce(cup, tie)

proc goOn(office: CompetitionOffice; plan: CupPlan; round: int) =
  ## Begin the next stage with those who are left, or end the cup.
  let cup = office.game.famous[plan.cup]
  if round >= plan.lastRound:
    office.endDraws(cup)
    return
  let next = plan.roundAfter(round)
  office.beginRound(cup, next)
  office.enterTeams(plan, next)
  office.draw(plan, next)

proc arrangeTies(office: CompetitionOffice; display: Display; cup: CompetitionId) =
  ## Put the matches into the calendar whose teams are both certain.
  let round = office.game.competitions[cup].currentRound
  for i, tie in office.readTies(cup):
    if not tie.isReady: continue
    let teams = [tie.home.team.get, tie.away.team.get]
    let date = office.game.competitions[cup].rounds[round].date
    office.fixtures.arrange(display, Arrangement(start: date.get, proposal: Proposal(
      competition: cup, round: round, teams: teams)))
    office.noteArranged(cup, i)

proc playCup*(office: CompetitionOffice; display: Display; plan: CupPlan) =
  ## What a cup does every day.
  let cup = office.game.famous[plan.cup]
  let today = office.game.today.get
  if today.isOn(seasonStart):
    office.findEntrants(plan)
    office.expect(cup, office.readEntrants(cup))
    office.planRounds(plan)
  let round = office.game.competitions[cup].currentRound
  if today.isOn(plan.start.get(seasonStart)):
    office.enterTeams(plan, 0)
    office.draw(plan, round)
  elif office.game.competitions[cup].isDrawDay(round, today): office.goOn(plan, round)
  office.arrangeTies(display, cup)
