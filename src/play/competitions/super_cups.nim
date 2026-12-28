## The super cups: two teams and one match, or one at home and one away, before the season begins.

import ../../sim/random
import ../../sim/competitions/[cup_draws, cup_plans, super_cups]
import ../../ui/display
import cup_entrants, cups, organizer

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
