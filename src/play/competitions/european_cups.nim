## The cups for clubs of all countries of Europe, and the two matches between their winners.

import std/[options, sequtils]
import ../../sim/[european_cups, random, season_days]
import ../../ui/[display, draw_news]
import ../countries/[free_days, seeding]
import chosen_entrants, cups, endings, european_entrants, european_places, groups, league_season,
       organizer, super_cups

const seedCount = 8

proc announceBan(organizer: Organizer; display: Display) =
  ## Tell why a club does not take part, if its country is played.
  let banned = bannedClubIn(organizer.game.today.get.year)
  if banned == "" or not organizer.game.leagues[belgium].isPlayed: return
  let club = organizer.findTeamNamed(banned)
  if club.isSome: display.tell(tellAboutBan(club.get))

proc chooseHost(organizer: Organizer; cup: EuropeanCup) =
  ## Decide where the final is: each season in another country, and no two of them in the same.
  var taken: seq[ClubId]
  for name in [championsLeague, cupWinnersCup, uefaCup]:
    let host = organizer.game.competitions[organizer.game.famous[name]].host
    if host.isSome: taken.add host.get
    if name == cup.plan.cup: break
  let host = organizer.game.chooseHost(taken, cup.leastSeats, organizer.random)
  let id = organizer.game.famous[cup.plan.cup]
  organizer.game.competitions[id].host = some(host)

proc beginSeason(organizer: Organizer; display: Display; cup: EuropeanCup) =
  ## Find out who takes part, and when.
  let id = organizer.game.famous[cup.plan.cup]
  if cup.qualification == champions:
    organizer.announceBan(display)
    organizer.world.sharePlaces(display)
  organizer.startSeason(id, @[])
  if cup.plan.groups.isSome: organizer.prepareGroups(id, cup.plan.groups.get)
  organizer.selectHolder(cup)
  organizer.chooseHost(cup)
  organizer.selectOthers(cup)
  organizer.expect(id, organizer.entrantsOf(id))
  if cup.qualification != champions: organizer.orderByRecord(id)
  organizer.seed(display, id, newSeqWith(seedCount, 1), hasBye = true)
  organizer.planRounds(id, cup.plan.rounds)
  organizer.keepLeaguesFree(id, cup.busyRounds)

proc playEuropeanCup*(organizer: Organizer; display: Display; cup: EuropeanCup) =
  ## What one of the three cups does every day.
  if organizer.game.today.get.isOn(seasonStart): organizer.beginSeason(display, cup)
  organizer.playOn(display, cup.plan)

proc endAfterwards(organizer: Organizer; name: FamousCompetition) =
  let cup = organizer.game.famous[name]
  if organizer.findEnding(cup) == justEnded: organizer.endDraws(cup)

proc holdEuropeanSuperCup*(organizer: Organizer; display: Display) =
  ## The winners of the first two cups play each other in winter.
  if organizer.game.today.get.isOn(seasonStart):
    let teams = [championsLeague, cupWinnersCup].mapIt(
      organizer.lastFinalOf(organizer.game.famous[it]).winner)
    organizer.holdTie(display, organizer.game.famous[europeanSuperCup], [teams[0], teams[1]],
                      europeanSuperRounds)
  organizer.endAfterwards(europeanSuperCup)

proc chooseSouthAmerican(organizer: Organizer): ClubId =
  ## One of the best clubs of a country that chance chooses.
  let name = southAmericans[organizer.random.below(southAmericans.len)]
  let nation = organizer.findCountryNamed(name)
  organizer.chooseEntrant(EntrantSearch(nation: nation, luck: 1)).get

proc holdWorldClubCup*(organizer: Organizer; display: Display) =
  ## The winner of the Champions League plays one of the best clubs of South America.
  let cup = organizer.game.famous[worldClubCup]
  if organizer.game.today.get.isOn(seasonStart):
    organizer.game.competitions[cup].host = some(organizer.findCountryNamed(japan))
    let european = organizer.lastFinalOf(organizer.game.famous[championsLeague]).winner
    organizer.holdTie(display, cup, [european, organizer.chooseSouthAmerican], worldClubRounds)
  organizer.endAfterwards(worldClubCup)
