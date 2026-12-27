## The super cups: two teams and one match, or one at home and one away, before the season begins.

import ../sim/[cup_draws, random, super_cups]
import ../ui/display
import competition_office, cup_entrants, cups

proc findTeams(office: CompetitionOffice; plan: SuperCupPlan): array[2, ClubId] =
  ## The champions and the winners of the cup, or somebody else if they are the same.
  let league = office.game.famous[plan.league]
  let champions = office.readLastFinal(league)
  result = [champions.winner, office.readLastFinal(office.game.famous[plan.nationalCup]).winner]
  if result[0] != result[1]: return
  case plan.substitute
  of runnerUp: result[1] = champions.second
  of secondInTable: result[1] = office.readTable(league).lines[1].club
  of nextBest:
    for club in office.orderClubs(plan.country, plan.league)[1 .. ^1]:
      if club != result[0]:
        result[1] = club
        return

proc holdSuperCup*(office: CompetitionOffice; display: Display; plan: SuperCupPlan) =
  ## Arrange a super cup on the first day of the season.
  let cup = office.game.famous[plan.cup]
  let teams = office.findTeams(plan)
  office.startSeason(cup, @teams)
  office.planRounds(cup, plan.rounds)
  office.enterDraw(cup, @teams)
  var random = office.readRandom
  var tie = office.readContenders(cup).pairInOrder(random)[0]
  office.storeTies(cup, @[tie])
  if plan.drawsAgain and random.below(2) == 1: swap(tie.home, tie.away)
  office.storeRandom(random)
  office.arrangeTie(display, cup, 0, tie)
