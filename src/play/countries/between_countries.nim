## What all competitions between countries share: the days without leagues, and who is seeded.

import std/[options, sequtils]
import ../../sim/[lists, teams]
import ../../sim/competitions/[competition_ranks, european_cups]
import ../../sim/transfers/market
import ../../ui/[competition_news, display]
import ../competitions/[european_places, organizer]

# --- Free days ---
# The days on which no league plays because of matches between countries.

proc keepLeaguesFree*(organizer: Organizer; cup: CompetitionId; rounds: Slice[int];
                      around = 0 .. 0; isPause = false) =
  ## Keep the days of some rounds free, and those around them if players have to travel.
  for country, division in topDivisions:
    if not organizer.game.leagues[country].isPlayed: continue
    for round in rounds:
      let date = organizer.game.competitions[cup].rounds[round].date
      if date.isNone: continue
      for days in around:
        organizer.reserveDay(date.get.daysLater(days), organizer.game.famous[division], isPause)

# --- Seeding ---
# Who is seeded in competitions between countries: those who did best against others from abroad.

proc rate(organizer: Organizer; team: ClubId): int =
  ## How good a team was against others from abroad, and how good its country was.
  template seasonsOf(id: ClubId): untyped = organizer.world.clubAnnals[id].europeanSeasons
  if organizer.game.isNational(team):
    return team.seasonsOf.rateNationalTeam(organizer.game.clubs[team].standing)
  var ofCountry: seq[History[EuropeanSeason]]
  for id, club in organizer.game.clubs:
    if club.nation == organizer.game.clubs[team].nation and not organizer.game.isNational(id):
      ofCountry.add id.seasonsOf
  team.seasonsOf.rateClub(ofCountry, organizer.game.season - organizer.game.firstSeason,
                          organizer.game.findPull(team))

proc orderByRecord*(organizer: Organizer; cup: CompetitionId; first = none(ClubId)) =
  ## Put those first who have the best record, but one team before all others if there is one.
  type Rated = tuple[team: ClubId; rating: int]
  var teams: seq[Rated]
  for team in organizer.entrantsOf(cup):
    teams.add (team, if some(team) == first: int.high else: organizer.rate(team))
  teams.sortBySwapping(proc (one, other: Rated): bool = one.rating > other.rating)
  organizer.replaceEntrants(cup, teams.mapIt(it.team))

proc seed*(organizer: Organizer; cup: CompetitionId; levels: seq[int]; hasBye = false) =
  ## Make the first entrants seeds of these levels, and tell the people whose teams they are.
  let teams = organizer.entrantsOf(cup)
  var seeds: seq[Seed]
  for i, level in levels: seeds.add Seed(team: teams[i], group: level)
  organizer.campaign(cup).seeds = seeds
  for seed in seeds:
    let news = organizer.game.tellAboutSeed(cup, seed.team, seed.group, hasBye)
    if news.isSome: organizer.display.tell(news.get)
