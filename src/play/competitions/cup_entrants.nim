## Who takes part in a domestic cup, in the order in which they enter it.

import std/[algorithm, options, sequtils]
import ../../sim/swap_sorting
import ../../sim/competitions/[competition_ranks, cup_draws, cup_plans]
import chosen_entrants, league_season, organizer

proc orderClubs*(organizer: Organizer; country: Country;
                 name: FamousCompetition): seq[ClubId] =
  ## The clubs of a division in the order of the last season.
  let division = organizer.game.famous[name]
  organizer.game.orderByLastSeason(organizer.findClubs(country, division), division)

proc listTeamsInEurope(organizer: Organizer): seq[ClubId] =
  ## All who take part in a European cup.
  result = @[]
  for name in [championsLeague, cupWinnersCup, uefaCup]:
    result.add organizer.entrantsOf(organizer.game.famous[name])

proc findClubsInEurope*(organizer: Organizer; country: Country): seq[ClubId] =
  ## Who also plays in one of the European cups.
  let nation = organizer.game.leagues[country].nations[0]
  let european = organizer.listTeamsInEurope
  result = @[]
  for id, club in organizer.game.clubs:
    if club.nation == some(nation) and not club.isUnder21 and id in european: result.add id

proc findRegionalEntrants(organizer: Organizer; plan: CupPlan): seq[ClubId] =
  ## The clubs of the lower divisions that do not play in Europe, and the last ones of the division
  ## above them until there are enough.
  let nation = organizer.game.leagues[plan.country].nations[0]
  let inEurope = organizer.listTeamsInEurope
  let lower = plan.divisions[0 .. ^2].mapIt(some(organizer.game.famous[it]))
  result = @[]
  for id, club in organizer.game.clubs:
    if club.nation == some(nation) and club.division in lower and id notin inEurope: result.add id
  for club in organizer.orderClubs(plan.country, plan.divisions[^1]).reversed:
    if result.len >= plan.teams: break
    if club notin inEurope and club notin result: result.add club

proc findEntrants*(organizer: Organizer; plan: CupPlan): seq[ClubId] =
  ## The clubs of the divisions that take part.
  if plan.drawRule == regional: return organizer.findRegionalEntrants(plan)
  if plan.drawRule == withSeeds:
    result = organizer.findClubsInEurope(plan.country)
  for name in plan.holders:
    let winner = organizer.lastFinalOf(organizer.game.famous[name]).winner
    if winner notin result: result.add winner
  for division in plan.divisions:
    for club in organizer.orderClubs(plan.country, division):
      if club notin result: result.add club
  result.setLen(min(result.len, plan.teams))

proc orderEntrants*(organizer: Organizer; plan: CupPlan; teams: seq[ClubId]): seq[ClubId] =
  ## The order in which they enter: by division if some are seeds, or by where in the country they
  ## are.
  result = teams
  case plan.drawRule
  of withSeeds: result.sortByWorth(teams.mapIt(-organizer.game.findTier(it)))
  of regional: result.sortByWorth(teams.mapIt(organizer.game.clubs[it].y))
  of byChance, lowerAtHome, asPlanned, seededLate: discard

proc fillUp*(organizer: Organizer; plan: CupPlan; cup: CompetitionId; entered: int) =
  ## Let clubs from below the divisions take part too.
  const extraLuck = 2
  let nation = organizer.game.leagues[plan.country].nations[0]
  let below = organizer.game.competitions[organizer.game.famous[plan.divisions[^1]]].divisionBelow
  for _ in entered ..< plan.teams:
    organizer.addEntrant(cup, organizer.chooseFromBelow(nation, below, cup, extraLuck))
