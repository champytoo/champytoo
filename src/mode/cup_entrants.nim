## Who takes part in a domestic cup, in the order in which they enter it.

import std/[algorithm, options, sequtils]
import ../sim/[competition_ranks, cup_draws, cup_plans, swap_sorting]
import chosen_entrants, competition_office, league_season

proc orderClubs*(office: CompetitionOffice; country: Country;
                 name: FamousCompetition): seq[ClubId] =
  ## The clubs of a division in the order of the last season.
  let division = office.game.famous[name]
  office.game.orderByLastSeason(office.findClubs(country, division), division)

proc listTeamsInEurope(office: CompetitionOffice): seq[ClubId] =
  ## All who take part in a European cup.
  for name in [championsLeague, cupWinnersCup, uefaCup]:
    result.add office.readEntrants(office.game.famous[name])

proc findClubsInEurope*(office: CompetitionOffice; country: Country): seq[ClubId] =
  ## Who also plays in one of the European cups.
  let nation = office.game.leagues[country].nations[0]
  let european = office.listTeamsInEurope
  office.refreshClubs
  for id, club in office.game.clubs:
    if club.nation == some(nation) and not club.isUnder21 and id in european: result.add id

proc findRegionalEntrants(office: CompetitionOffice; plan: CupPlan): seq[ClubId] =
  ## The clubs of the lower divisions that do not play in Europe, and the last ones of the division
  ## above them until there are enough.
  let nation = office.game.leagues[plan.country].nations[0]
  let inEurope = office.listTeamsInEurope
  let lower = plan.divisions[0 .. ^2].mapIt(some(office.game.famous[it]))
  office.refreshClubs
  for id, club in office.game.clubs:
    if club.nation == some(nation) and club.division in lower and id notin inEurope: result.add id
  for club in office.orderClubs(plan.country, plan.divisions[^1]).reversed:
    if result.len >= plan.teams: break
    if club notin inEurope and club notin result: result.add club

proc findEntrants*(office: CompetitionOffice; plan: CupPlan): seq[ClubId] =
  ## The clubs of the divisions that take part.
  if plan.drawRule == regional: return office.findRegionalEntrants(plan)
  if plan.drawRule == withSeeds:
    result = office.findClubsInEurope(plan.country)
  for name in plan.holders:
    let winner = office.readLastFinal(office.game.famous[name]).winner
    if winner notin result: result.add winner
  for division in plan.divisions:
    for club in office.orderClubs(plan.country, division):
      if club notin result: result.add club
  result.setLen(min(result.len, plan.teams))

proc orderEntrants*(office: CompetitionOffice; plan: CupPlan; teams: seq[ClubId]): seq[ClubId] =
  ## The order in which they enter: by division if some are seeds, or by where in the country they
  ## are.
  let game = office.game
  result = teams
  case plan.drawRule
  of withSeeds: result.sortBySwapping(proc (one, other: ClubId): bool =
    game.findTier(one) < game.findTier(other))
  of regional: result.sortBySwapping(proc (one, other: ClubId): bool =
    game.clubs[one].y > game.clubs[other].y)
  of byChance, lowerAtHome, asPlanned, seededLate: discard

proc fillUp*(office: CompetitionOffice; plan: CupPlan; cup: CompetitionId; entered: int) =
  ## Let clubs from below the divisions take part too.
  const extraLuck = 2
  let nation = office.game.leagues[plan.country].nations[0]
  let below = office.game.competitions[office.game.famous[plan.divisions[^1]]].divisionBelow
  for _ in entered ..< plan.teams:
    office.addEntrant(cup, office.chooseFromBelow(nation, below, cup, extraLuck))
