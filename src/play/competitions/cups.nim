## Cups from the first draw to the final, by their plans, and super cups before the season.

import std/[options, sequtils]
import ../../sim/[calendar, games, random]
import ../../sim/competitions/[cup_draws, cup_plans, domestic_cups, tables]
import ../../ui/[display, match_news]
import ../matches/arranging
import entrants, groups, league_season, organizer

# --- Endings ---
# Whether a competition has just played its last matches so far, so that somebody has to go on.

type Ending* = enum
  stillGoing, endedBefore, justEnded

proc arePlayed(organizer: Organizer; id: CompetitionId): bool =
  ## Are all matches in the tables of a competition played?
  for group in 0 ..< organizer.game.competitions[id].groups:
    if not organizer.tableOf(id, group).isOver: return false
  true

proc findEnding*(organizer: Organizer; id: CompetitionId; delay = 0): Ending =
  ## A competition has just ended on the first working day after the last match that is arranged. In
  ## those between countries, work goes on at weekends. It can wait some days longer.
  let competition = organizer.game.competitions[id]
  let today = organizer.game.today.get.daysLater(-delay)
  if competition.lastMatch.isNone or today <= competition.lastMatch.get: return stillGoing
  let isInGroups = competition.groups != 0 and competition.currentRound < competition.rounds.len and
    competition.rounds[competition.currentRound].isInGroups
  if isInGroups and not organizer.arePlayed(id): return stillGoing
  let workDay = if competition.kind == international: competition.lastMatch.get.dayAfter
                else: competition.lastMatch.get.nextWorkingDay
  if today == workDay: justEnded else: endedBefore

# --- Cups ---
# A cup from the first draw to the final, by its plan.
#
# The cup itself only draws: who wins a match goes on by the rules for all matches. On the day
# after a round, those who are left are drawn again, with a place kept for who wins a replay.

proc planRounds*(organizer: Organizer; cup: CompetitionId; plans: seq[PlannedRound]) =
  ## Give each round its day.
  template rounds: untyped = organizer.game.competitions[cup].rounds
  rounds.setLen(plans.len)
  for i, planned in plans:
    let date = if planned.day.isSome: some(planned.day.get.dateFor(organizer.game.season))
               else: rounds[i].date
    rounds[i] = CompetitionRound(stage: planned.stage, leg: planned.leg, date: date,
                                 afterDraw: planned.afterDraw, limit: planned.limit,
                                 groundRule: planned.groundRule)

proc keepDaysFree(organizer: Organizer; plan: CupPlan) =
  ## Keep divisions from playing on the days of the cup.
  let rounds = organizer.game.competitions[organizer.game.famous[plan.cup]].rounds
  for pause in plan.breaks:
    for round in pause.rounds:
      if rounds[round].date.isNone: continue
      for division in pause.divisions:
        organizer.reserveDay(rounds[round].date.get, organizer.game.famous[division],
                             isPause = false)

proc beginCup(organizer: Organizer; plan: CupPlan) =
  ## Prepare the season of a cup.
  let cup = organizer.game.famous[plan.cup]
  let clubs = organizer.findEntrants(plan)
  organizer.startSeason(cup, clubs)
  if plan.isFilledUp: organizer.fillUp(plan, cup, clubs.len)
  if plan.drawRule != asPlanned: organizer.expect(cup, organizer.entrantsOf(cup))
  let entrants = organizer.orderEntrants(plan, organizer.entrantsOf(cup))
  organizer.replaceEntrants(cup, entrants)
  if plan.drawRule == withSeeds:
    let firstDivision = organizer.orderClubs(plan.country, plan.divisions[0])
    organizer.campaign(cup).seeds = entrants[0 ..< firstDivision.len].mapIt(
      Seed(team: it, group: 1))
  organizer.planRounds(cup, plan.rounds)
  organizer.keepDaysFree(plan)
  if plan.groups.isSome: organizer.prepareGroups(cup, plan.groups.get)

func isDrawDay(cup: Competition; round: int; today: Date): bool =
  ## Is it the first working day after a round, or after its second leg?
  if round >= cup.rounds.len: return false # after the final
  let last = if cup.rounds[round].leg == firstLeg: round + 1 else: round
  let date = cup.rounds[last].date
  date.isSome and today == date.get.nextWorkingDay

proc enterTeams(organizer: Organizer; plan: CupPlan; round: int) =
  ## Let those join who begin in a round.
  let cup = organizer.game.famous[plan.cup]
  for entry in plan.entries:
    if entry.round == round: organizer.enterDraw(cup, organizer.entrantsOf(cup)[entry.teams])

proc findRank(organizer: Organizer; plan: CupPlan; contender: Contender): Rank =
  let club = contender.team.get
  for i, name in plan.divisions:
    let division = organizer.game.famous[name]
    if organizer.game.clubs[club].division != some(division): continue
    for line, standing in organizer.tableOf(division).lines:
      if standing.club == club: return some((division: i, line: line))
  none(tuple[division, line: int])

proc arrangeTie*(organizer: Organizer; display: Display; cup: CompetitionId; round: int;
                 tie: Tie; delay = 0) =
  ## Put a match into the calendar on the day of its round, or so many days later.
  let date = organizer.game.competitions[cup].rounds[round].date.get.daysLater(delay)
  let teams = [tie.home.team.get, tie.away.team.get]
  organizer.planner.arrange(display, Arrangement(start: date, proposal: Proposal(
    competition: cup, round: round, teams: teams)))

proc drawByRule(organizer: Organizer; plan: CupPlan; round: int): seq[Tie] =
  const (seededRound, lastRoundForLower) = (2, 5)
  let cup = organizer.game.famous[plan.cup]
  let contenders = organizer.contendersOf(cup)
  result = @[]
  if plan.knockoutOrder.len > 0 and round == plan.firstKnockout:
    result = contenders.pairInOrder(organizer.random)
    return
  case plan.drawRule
  of byChance, lowerAtHome: result = contenders.drawTies(organizer.random)
  of withSeeds:
    let seeds = organizer.campaign(cup).seeds.mapIt(it.team)
    result = contenders.drawWithSeeds(seeds, if round == seededRound: seeds.len else: 0,
                                      organizer.random)
  of seededLate:
    const fewestTeams = 16
    if round >= plan.seededFrom and contenders.len >= fewestTeams:
      result = contenders.drawSeedsApart(organizer.campaign(cup).seeds, organizer.random)
    else: result = contenders.drawFreely(organizer.random)
  of regional:
    let entrants = organizer.entrantsOf(cup)
    result = contenders.drawRegional(entrants[0 ..< entrants.len div 2], organizer.random)
  of asPlanned:
    for pairing in plan.pairings[round]:
      result.add Tie(home: contenders[pairing[0]], away: contenders[pairing[1]])
  if plan.drawRule == lowerAtHome and round <= lastRoundForLower:
    for tie in result.mitems:
      tie.letLowerPlayAtHome(organizer.findRank(plan, tie.home), organizer.findRank(plan, tie.away))

proc tellAboutDraw(organizer: Organizer; display: Display; cup: CompetitionId; tie: Tie) =
  ## Tell the people whose teams were drawn before it is certain who plays.
  let teams = [homeSide: [tie.home.team, tie.home.other], awaySide: [tie.away.team, tie.away.other]]
  display.tell(organizer.planner, cup, organizer.game.tellAboutDraw(cup, teams))

proc draw(organizer: Organizer; display: Display; plan: CupPlan; round: int) =
  ## Draw who meets whom, and tell everybody.
  let cup = organizer.game.famous[plan.cup]
  if plan.areGroupsAt(round):
    organizer.drawGroups(display, cup, plan.groups.get)
    return
  let ties = organizer.drawByRule(plan, round)
  if plan.drawRule != asPlanned: organizer.keepTies(cup, ties)
  for tie in ties:
    if plan.isQuiet: organizer.arrangeTie(display, cup, round, tie)
    else: organizer.tellAboutDraw(display, cup, tie)

proc goOn(organizer: Organizer; display: Display; plan: CupPlan; round: int) =
  ## Begin the next stage with those who are left, or end the cup.
  let cup = organizer.game.famous[plan.cup]
  if round >= plan.lastRound:
    organizer.endDraws(cup)
    return
  if plan.lateRound == some(round): organizer.expect(cup, organizer.entrantsOf(cup))
  let next = plan.roundAfter(round)
  if plan.areGroupsAt(round):
    organizer.beginKnockout(cup, next, organizer.listThrough(cup, plan.knockoutOrder))
  else: organizer.beginRound(cup, next)
  organizer.enterTeams(plan, next)
  organizer.draw(display, plan, next)

proc arrangeTies(organizer: Organizer; display: Display; cup: CompetitionId) =
  ## Put the matches into the calendar whose teams are both certain.
  for i, tie in organizer.tiesOf(cup):
    if not tie.isReady: continue
    organizer.arrangeTie(display, cup, organizer.game.competitions[cup].currentRound, tie)
    organizer.campaign(cup).draw[i].isArranged = true

proc playOn*(organizer: Organizer; display: Display; plan: CupPlan) =
  ## What a cup does every day once it is known who takes part.
  let cup = organizer.game.famous[plan.cup]
  let today = organizer.game.today.get
  let round = organizer.game.competitions[cup].currentRound
  if plan.groups.isSome and organizer.game.competitions[cup].rounds[round].isInGroups:
    organizer.judgeGroups(display, cup, plan.groups.get, forgetsLast = plan.cup == dutchCup)
  if today.isOn(plan.start.get(seasonStart)):
    organizer.enterTeams(plan, 0)
    organizer.draw(display, plan, round)
  elif (if plan.isQuiet: organizer.findEnding(cup, ord(plan.lateRound == some(round))) == justEnded
        else: organizer.game.competitions[cup].isDrawDay(round, today)):
    organizer.goOn(display, plan, round)
  if not plan.isQuiet: organizer.arrangeTies(display, cup)

proc playCup*(organizer: Organizer; display: Display; plan: CupPlan) =
  ## What a domestic cup does every day.
  if organizer.game.today.get.isOn(seasonStart): organizer.beginCup(plan)
  organizer.playOn(display, plan)

proc playLeagueCup*(organizer: Organizer; display: Display) =
  ## The same for the English League Cup, whose plan depends on how many clubs play in Europe.
  if organizer.game.today.get.isOn(seasonStart):
    organizer.world.lateEntrants = organizer.findClubsInEurope(england).len
  organizer.playCup(display, planLeagueCup(organizer.world.lateEntrants))

# --- Super cups ---
# The super cups: two teams and one match, or one at home and one away, before the season begins.

proc findTeams(organizer: Organizer; plan: SuperCupPlan): array[2, ClubId] =
  ## The champions and the winners of the cup, or somebody else if they are the same.
  let league = organizer.game.famous[plan.league]
  let champions = organizer.lastFinalOf(league)
  result = [champions.winner, organizer.lastFinalOf(organizer.game.famous[plan.nationalCup]).winner]
  if result[0] != result[1]: return
  case plan.substitute
  of runnerUp: result[1] = champions.second
  of secondInTable: result[1] = organizer.tableOf(league).lines[1].club
  of nextBest:
    for club in organizer.orderClubs(plan.country, plan.league)[1 .. ^1]:
      if club != result[0]:
        result[1] = club
        return

proc holdTie*(organizer: Organizer; display: Display; cup: CompetitionId;
              teams: array[2, ClubId]; rounds: seq[PlannedRound]; drawsAgain = false) =
  ## Let two teams play for a cup.
  organizer.startSeason(cup, @teams)
  organizer.planRounds(cup, rounds)
  organizer.enterDraw(cup, @teams)
  var tie = organizer.contendersOf(cup).pairInOrder(organizer.random)[0]
  organizer.keepTies(cup, @[tie])
  if drawsAgain and organizer.random.below(2) == 1: swap(tie.home, tie.away)
  organizer.arrangeTie(display, cup, 0, tie)

proc holdSuperCup*(organizer: Organizer; display: Display; plan: SuperCupPlan) =
  ## Arrange a super cup on the first day of the season.
  organizer.holdTie(display, organizer.game.famous[plan.cup], organizer.findTeams(plan),
                    plan.rounds, plan.drawsAgain)
