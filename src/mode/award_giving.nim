## Choose who gets the awards of a season and of a month, and tell the people whom it concerns.
##
## Whoever keeps the game says how: that is an `AwardOffice`.

import std/options
import ../sim/[awards, career_notes, careers, games, honors, teams]
import ../ui/[award_news, display]
export awards, career_notes, careers, games, honors

type AwardOffice* = ref object of RootObj
  display*: Display
  rewardsFouls*: bool ## as the original does: the fair play award is for the most cards
  countsRareMatches*: bool ## the same: a few matches in Europe count as much as many

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to do this")

method game*(office: AwardOffice): var Game {.base, gcsafe.} = fail()

method listEntrants*(office: AwardOffice; division: CompetitionId): seq[ClubId] {.base, gcsafe.} =
  fail()

method isEntered*(office: AwardOffice; player: PlayerId;
                  division: CompetitionId): bool {.base, gcsafe.} =
  ## Has a player to do with a division this season?
  fail()

method readCareer*(office: AwardOffice; player: PlayerId): Career {.base, gcsafe.} =
  ## With this season so far.
  fail()

method store*(office: AwardOffice; player: PlayerId) {.base, gcsafe.} =
  ## Keep what has changed about somebody.
  fail()

method store*(office: AwardOffice; manager: ManagerId) {.base, gcsafe.} = fail()

method noteInCareer*(office: AwardOffice; team: ClubId; note: CareerNote) {.base, gcsafe.} =
  ## Write something down about the manager of a team.
  fail()

method keepEuropean*(office: AwardOffice; winner: PlayerId; club: ClubId) {.base, gcsafe.} =
  ## Write down who the footballer of the year in Europe is, before anything else of this season.
  fail()

method keepHonors*(office: AwardOffice; country: Country; honors: Honors) {.base, gcsafe.} =
  ## Write down who has won the awards of a country. `findLastClub` tells where a player did.
  fail()

method keepMonth*(office: AwardOffice; country: Country; division: int;
                  award: MonthlyAward) {.base, gcsafe.} =
  ## Write down the manager of this month in a division, which is counted from 0 in its country.
  fail()

proc findLastClub*(office: AwardOffice; player: PlayerId): ClubId =
  ## The club of a player, or the last one that he had.
  result = office.game.players[player].club.get
  if office.game.isReal(result): return
  for season in office.readCareer(player):
    if season.club.isSome and season.club.get != result: return season.club.get

proc readDivisions(office: AwardOffice; country: Country): seq[DivisionSeason] =
  ## What everybody has done in each division of a country. The season of a player is counted anew.
  let divisions = office.game.leagues[country].divisions
  let year = office.game.season
  result = @[]
  for division in divisions: result.add DivisionSeason(teams: office.listEntrants(division))
  for id in office.game.players.ids:
    var career: Career
    for i, division in divisions:
      if not office.isEntered(id, division): continue
      if career.len == 0: career = office.readCareer(id)
      result[i].players.add (id, career.sumSeason(year, result[i].teams))
    if career.len > 0:
      template player: untyped = office.game.players[id]
      player.season = career.sumSeason(year, [player.playsFor])
      office.store(id)

proc tell(office: AwardOffice; news: Message) =
  ## Tell the person who leads the team, if there is one.
  if office.game.isLedByHuman(news.team): office.display.tell(news)

proc raiseReputation(office: AwardOffice; id: PlayerId; least: int) =
  template player: untyped = office.game.players[id]
  player.reputation = max(player.reputation, least)
  office.store(id)

proc honorEuropean(office: AwardOffice): PlayerId =
  ## The footballer of the year in Europe.
  result = office.game.findBestEuropean(office.countsRareMatches).get
  office.tell(office.game.europeanNews(result, office.findLastClub(result)))
  office.raiseReputation(result, europeanReputation)

proc honorPlayers(office: AwardOffice; country: Country; honors: Honors) =
  let standard = office.game.competitions[office.game.leagues[country].divisions[0]].standard
  for award, winner in honors.players:
    if winner.isNone: continue
    office.tell(office.game.playerNews(winner.get, office.findLastClub(winner.get), award))
    office.raiseReputation(winner.get, award.reputationFor(standard))

proc honorManagers(office: AwardOffice; country: Country; honors: Honors;
                   divisions: seq[DivisionSeason]) =
  ## Tell of the managers of the year, and note in the career of each manager how the season was.
  for i, division in office.game.leagues[country].divisions:
    for manager in office.game.managers.items:
      if manager.club.isSome and manager.club.get in divisions[i].teams:
        office.noteInCareer(manager.club.get,
                            CareerNote(event: earnedPoints, number: manager.points))
    let best = honors.managers[i]
    if best.isNone: continue
    office.tell(office.game.managerNews(best.get, division))
    template manager: untyped = office.game.managers[best.get]
    manager.reputation = max(manager.reputation,
                             office.game.competitions[division].standard.reputationFor)
    office.store(best.get)

proc noteHonor(office: AwardOffice; manager: ManagerId; event: CareerEvent;
               division: CompetitionId) =
  office.noteInCareer(office.game.managers[manager].club.get,
                      CareerNote(event: event, competition: some(division)))

proc giveAnnualAwards*(office: AwardOffice) =
  ## Choose who gets the awards of this season.
  var european: Option[PlayerId]
  for country in office.game.listPlayed:
    let divisions = office.readDivisions(country)
    let honors = office.game.chooseHonors(country, divisions, office.rewardsFouls)
    if european.isNone: european = some(office.honorEuropean)
    office.honorPlayers(country, honors)
    office.honorManagers(country, honors, divisions)
    office.keepEuropean(european.get, office.findLastClub(european.get))
    office.keepHonors(country, honors)
    for i, division in office.game.leagues[country].divisions:
      if honors.managers[i].isSome:
        office.noteHonor(honors.managers[i].get, managerOfTheYear, division)

proc giveMonthlyAward(office: AwardOffice; country: Country; number: int) =
  ## Choose the manager of the month in a division of a country.
  let division = office.game.leagues[country].divisions[number]
  let best = office.game.findManagerOfMonth(office.listEntrants(division))
  if best.isNone: return
  let manager = office.game.managers[best.get]
  office.keepMonth(country, number, MonthlyAward(manager: best.get, club: manager.club.get))
  office.noteHonor(best.get, managerOfTheMonth, division)
  if manager.human.isSome: office.display.tell(office.game.monthlyNews(best.get, division))

proc giveMonthlyAwards*(office: AwardOffice) =
  ## Choose the managers of this month, and let everybody begin the next one without points.
  for country in office.game.listPlayed:
    if country.hasMonthlyAwards(office.game.today.get.month):
      for number in 0 ..< office.game.leagues[country].divisions.len:
        office.giveMonthlyAward(country, number)
  for id in office.game.managers.ids:
    office.game.managers[id].monthPoints = 0
    office.store(id)
