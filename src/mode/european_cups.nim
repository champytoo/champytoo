## The cups for clubs of all countries of Europe, and the two matches between their winners.

import std/[options, sequtils]
import ../sim/[european_cups, random, season_days]
import ../ui/[display, draw_news]
import chosen_entrants, competition_office, cups, endings, european_entrants, european_places,
    free_days, groups, league_season, seeding, super_cups

const seedCount = 8

proc announceBan(office: CompetitionOffice; display: Display) =
  ## Tell why a club does not take part, if its country is played.
  let banned = bannedClubIn(office.game.today.get.year)
  if banned == "" or not office.game.leagues[belgium].isPlayed: return
  let club = office.findTeamNamed(banned)
  if club.isSome: display.tell(tellAboutBan(club.get))

proc chooseHost(office: CompetitionOffice; cup: EuropeanCup) =
  ## Decide where the final is: each season in another country, and no two of them in the same.
  var taken: seq[ClubId]
  for name in [championsLeague, cupWinnersCup, uefaCup]:
    let host = office.game.competitions[office.game.famous[name]].host
    if host.isSome: taken.add host.get
    if name == cup.plan.cup: break
  office.refreshClubs
  var random = office.readRandom
  let host = office.game.chooseHost(taken, cup.leastSeats, random)
  office.storeRandom(random)
  let id = office.game.famous[cup.plan.cup]
  office.game.competitions[id].host = some(host)
  office.storeCompetition(id)

proc beginSeason(office: CompetitionOffice; display: Display; cup: EuropeanCup) =
  ## Find out who takes part, and when.
  let id = office.game.famous[cup.plan.cup]
  if cup.qualification == champions:
    office.announceBan(display)
    office.places.sharePlaces(display)
  office.startSeason(id, @[])
  if cup.plan.groups.isSome: office.prepareGroups(id, cup.plan.groups.get)
  office.selectHolder(cup)
  office.chooseHost(cup)
  office.selectOthers(cup)
  office.expect(id, office.readEntrants(id))
  if cup.qualification != champions: office.orderByRecord(id)
  office.seed(display, id, newSeqWith(seedCount, 1), hasBye = true)
  office.planRounds(id, cup.plan.rounds)
  office.keepLeaguesFree(id, cup.busyRounds)

proc playEuropeanCup*(office: CompetitionOffice; display: Display; cup: EuropeanCup) =
  ## What one of the three cups does every day.
  if office.game.today.get.isOn(seasonStart): office.beginSeason(display, cup)
  office.playOn(display, cup.plan)

proc endAfterwards(office: CompetitionOffice; name: FamousCompetition) =
  let cup = office.game.famous[name]
  if office.findEnding(cup) == justEnded: office.endDraws(cup)

proc holdEuropeanSuperCup*(office: CompetitionOffice; display: Display) =
  ## The winners of the first two cups play each other in winter.
  if office.game.today.get.isOn(seasonStart):
    let teams = [championsLeague, cupWinnersCup].mapIt(
      office.readLastFinal(office.game.famous[it]).winner)
    office.holdTie(display, office.game.famous[europeanSuperCup], [teams[0], teams[1]],
                   europeanSuperRounds)
  office.endAfterwards(europeanSuperCup)

proc chooseSouthAmerican(office: CompetitionOffice): ClubId =
  ## One of the best clubs of a country that chance chooses.
  office.refreshClubs
  var random = office.readRandom
  let nation = office.findCountryNamed(southAmericans[random.below(southAmericans.len)])
  office.storeRandom(random)
  office.chooseEntrant(EntrantSearch(nation: nation, luck: 1)).get

proc holdWorldClubCup*(office: CompetitionOffice; display: Display) =
  ## The winner of the Champions League plays one of the best clubs of South America.
  let cup = office.game.famous[worldClubCup]
  if office.game.today.get.isOn(seasonStart):
    office.game.competitions[cup].host = some(office.findCountryNamed(japan))
    office.storeCompetition(cup)
    let european = office.readLastFinal(office.game.famous[championsLeague]).winner
    office.holdTie(display, cup, [european, office.chooseSouthAmerican], worldClubRounds)
  office.endAfterwards(worldClubCup)
