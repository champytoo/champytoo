## The cups for clubs of all countries of Europe, and the two matches between their winners.

import std/[options, sequtils]
import ../../sim/[calendar, random]
import ../../sim/competitions/european_cups
import ../../ui/[competition_news, display]
import ../countries/between_countries
import cups, entrants, european_places, groups, league_season, organizer

const seedCount = 8

proc announceBan(organizer: Organizer) =
  ## Tell why a club does not take part, if its country is played.
  if not organizer.game.leagues[belgium].isPlayed: return
  let club = organizer.findBanned
  if club.isSome: organizer.display.tell(tellAboutBan(club.get))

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

proc beginSeason(organizer: Organizer; cup: EuropeanCup) =
  ## Find out who takes part, and when.
  let id = organizer.game.famous[cup.plan.cup]
  if cup.qualification == champions:
    organizer.announceBan
    organizer.world.sharePlaces(organizer.display)
  organizer.startSeason(id, @[])
  if cup.plan.groups.isSome:
    organizer.setGroupCount(id, cup.plan.knockoutOrder.mapIt(it.group).max + 1)
    organizer.prepareGroups(id, cup.plan.groups.get)
  organizer.selectHolder(cup)
  organizer.chooseHost(cup)
  organizer.selectOthers(cup)
  organizer.expect(id, organizer.entrantsOf(id))
  if cup.qualification != champions: organizer.orderByRecord(id)
  organizer.seed(id, newSeqWith(seedCount, 1), hasBye = true)
  organizer.planRounds(id, cup.plan.rounds)
  organizer.keepLeaguesFree(id, cup.busyRounds)

proc playEuropeanCup*(organizer: Organizer; cup: EuropeanCup) =
  ## What one of the three cups does every day.
  if organizer.game.today.get.isOn(seasonStart): organizer.beginSeason(cup)
  organizer.playOn(cup.plan)

proc endAfterwards(organizer: Organizer; name: FamousCompetition) =
  let cup = organizer.game.famous[name]
  if organizer.findEnding(cup) == justEnded: organizer.endDraws(cup)

proc holdEuropeanSuperCup*(organizer: Organizer) =
  ## The winners of the first two cups play each other in winter.
  if organizer.game.today.get.isOn(seasonStart):
    let teams = [championsLeague, cupWinnersCup].mapIt(
      organizer.lastFinalOf(organizer.game.famous[it]).winner)
    organizer.holdTie(organizer.game.famous[europeanSuperCup], [teams[0], teams[1]],
                      europeanSuperRounds)
  organizer.endAfterwards(europeanSuperCup)

proc chooseSouthAmerican(organizer: Organizer): Option[ClubId] =
  ## One of the best clubs of a country that chance chooses. If a database has no clubs there, the
  ## next country is asked.
  result = none(ClubId)
  let first = organizer.random.below(southAmericans.len)
  for i in 0 .. southAmericans.high:
    let nation = organizer.findCountryNamed(southAmericans[(first + i) mod southAmericans.len])
    result = organizer.chooseEntrant(EntrantSearch(nation: nation, luck: 1))
    if result.isSome: return

proc holdWorldClubCup*(organizer: Organizer) =
  ## The winner of the Champions League plays one of the best clubs of South America, if there is
  ## any.
  let cup = organizer.game.famous[worldClubCup]
  if organizer.game.today.get.isOn(seasonStart):
    organizer.game.competitions[cup].host = some(organizer.findCountryNamed(japan))
    let european = organizer.lastFinalOf(organizer.game.famous[championsLeague]).winner
    let southAmerican = organizer.chooseSouthAmerican
    if southAmerican.isSome:
      organizer.holdTie(cup, [european, southAmerican.get], worldClubRounds)
  organizer.endAfterwards(worldClubCup)
