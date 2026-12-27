## Who is seeded in competitions between countries: those who did best against others from abroad.

import std/[options, sequtils]
import ../sim/[european_records, swap_sorting, teams]
import ../ui/[display, draw_news]
import competition_office, european_places

proc rate(office: CompetitionOffice; team: ClubId): int =
  ## How good a team was against others from abroad, and how good its country was.
  let own = office.places.readRecord(team)
  if office.game.isNational(team): return own.rateCountry(office.game.clubs[team].standing)
  var ofCountry: seq[EuropeanRecord]
  for id, club in office.game.clubs:
    if club.nation == office.game.clubs[team].nation and not office.game.isNational(id):
      ofCountry.add office.places.readRecord(id)
  own.rateClub(ofCountry, office.game.season - office.game.firstSeason, office.findStanding(team))

proc orderByRecord*(office: CompetitionOffice; cup: CompetitionId; first = none(ClubId)) =
  ## Put those first who have the best record, but one team before all others if there is one.
  office.refreshClubs
  type Rated = tuple[team: ClubId, rating: int]
  var teams: seq[Rated]
  for team in office.readEntrants(cup):
    teams.add (team, if some(team) == first: int.high else: office.rate(team))
  teams.sortBySwapping(proc (one, other: Rated): bool = one.rating > other.rating)
  office.replaceEntrants(cup, teams.mapIt(it.team))

proc seed*(office: CompetitionOffice; display: Display; cup: CompetitionId; levels: seq[int];
           hasBye = false) =
  ## Make the first entrants seeds of these levels, and tell the people whose teams they are.
  let teams = office.readEntrants(cup)
  var seeds: seq[Seed]
  for i, level in levels: seeds.add Seed(team: teams[i], group: level)
  office.storeSeeds(cup, seeds)
  for seed in seeds:
    office.refresh(seed.team)
    let news = office.game.tellAboutSeed(cup, seed.team, seed.group, hasBye)
    if news.isSome: display.tell(news.get)
