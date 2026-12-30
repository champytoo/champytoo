## The awards of a season and of a month: choosing who gets them, and looking at them later.

import std/options
import ../../sim/[games, teams]
import ../../sim/competitions/awards
import ../../sim/managers/career_notes
import ../../sim/matches/permits
import ../../sim/players/careers
import ../../ui/[awards, competition_news, display, list_pages, page_parts]
import ../../world/[bookkeeping, record_books]
import everybody

# --- Looking at awards ---
# Let the player look at the awards of the seasons and at the managers of the month.

func nextCountry(game: Game; country: Country): Option[Country] =
  ## The one that a button leads to, if there is another.
  if game.listPlayed.len > 1: some(game.countryAfter(country)) else: none(Country)

proc showAnnualAwards*(display: Display; game: Game; years: seq[AnnualAwards]) =
  ## Show the awards, from this season back, until the player leaves them.
  var country = game.chooseFirst({low(Country) .. high(Country)}).get
  var view = thisSeason
  var pages = Pages(shown: 1)
  while true:
    let next = game.nextCountry(country)
    pages.count = game.countPages(view)
    display.show(annualAwardsPage(display.lettering, game, years, pages, country, view, next))
    let number = display.ask
    if number == doneTarget: return
    elif number == nextCountryTarget: country = next.get
    elif number in [laterSeasons, earlierSeasons]:
      pages.shown = display.turnPage(pages.shown, pages.count,
                                     if number == earlierSeasons: 1 else: -1)
    else:
      view = AwardsView.clicked(number)
      pages.shown = 1

proc showMonthlyAwards*(display: Display; game: Game; seasons: seq[SeasonMonths]) =
  ## Show the managers of the month, first of a country that has one this month. The seasons go back
  ## from this one.
  let latest = seasons[0].awards[game.today.get.month]
  var withWinner: set[Country]
  for country, winners in latest:
    if winners.len > 0 and winners[0].isSome: withWinner.incl country
  var country = game.chooseFirst(withWinner)
  if country.isNone: return
  var pages = Pages(shown: 1, count: seasons.len)
  while true:
    let next = game.nextCountry(country.get)
    display.show(monthlyAwardsPage(display.lettering, game, seasons[pages.shown - 1], country.get,
                                   next, hasOthers = pages.count > 1))
    let number = display.ask
    if number == doneTarget: return
    elif number == nextCountryTarget: country = next
    elif number in [laterSeasons, earlierSeasons]:
      pages.shown = display.turnPage(pages.shown, pages.count,
                                     if number == earlierSeasons: 1 else: -1)

# --- Giving awards ---
# Choose who gets them, tell the people whom it concerns, and show them all.

template game(people: People): untyped = people.world.game

template latest(people: People): AnnualAwards = people.world.trophies.seasons[0]
  ## Those of this season, once they have begun with the best player in Europe.

func findLastClub(world: World; player: PlayerId): ClubId =
  ## The club of a player, or the last one that he had.
  result = world.game.players[player].club.get
  if world.game.isReal(result): return
  for season in world.careerNow(player):
    if season.club.isSome and season.club.get != result: return season.club.get

func isEntered(world: World; player: PlayerId; division: CompetitionId): bool =
  ## Has a player to do with a division this season?
  world.playerAnnals[player].eligibilities[int(division)] != isFree

func readDivisions(world: World; country: Country): seq[DivisionSeason] =
  ## What everybody has done in each division of a country. The season of a player is counted anew.
  let divisions = world.game.leagues[country].divisions
  let year = world.game.season
  result = @[]
  for division in divisions:
    result.add DivisionSeason(teams: world.campaigns[division].entrants)
  for id in world.game.players.ids:
    var career: Career
    for i, division in divisions:
      if not world.isEntered(id, division): continue
      if career.len == 0: career = world.careerNow(id)
      result[i].players.add (id, career.sumSeason(year, result[i].teams))
    if career.len > 0:
      template player: untyped = world.game.players[id]
      player.season = career.sumSeason(year, [player.playsFor])

# What the winners get

proc tell(people: People; news: Message) =
  ## Tell the person who leads the team, if there is one.
  if people.game.isLedByHuman(news.team): people.display.tell(news)

func raiseReputation(world: World; id: PlayerId; least: int) =
  template player: untyped = world.game.players[id]
  player.reputation = max(player.reputation, least)

proc honorEuropean(people: People): PlayerId =
  ## The footballer of the year in Europe.
  let countsRareMatches = rareEuropeanMatches in people.kept
  result = people.game.findBestEuropean(countsRareMatches).get
  people.tell(people.game.europeanNews(result, people.world.findLastClub(result)))
  people.world.raiseReputation(result, europeanReputation)

proc honorPlayers(people: People; country: Country; honors: Honors) =
  let standard = people.game.competitions[people.game.leagues[country].divisions[0]].standard
  for award, winner in honors.players:
    if winner.isNone: continue
    let club = people.world.findLastClub(winner.get)
    people.tell(people.game.playerNews(winner.get, club, award))
    people.world.raiseReputation(winner.get, award.reputationFor(standard))

proc honorManagers(people: People; country: Country; honors: Honors;
                   divisions: seq[DivisionSeason]) =
  ## Tell of the managers of the year, and note in the career of each manager how the season was.
  for i, division in people.game.leagues[country].divisions:
    for manager in people.game.managers.items:
      if manager.club.isSome and manager.club.get in divisions[i].teams:
        people.world.noteInCareer(people.game, manager.club.get,
                                  CareerNote(event: earnedPoints, number: manager.points))
    let best = honors.managers[i]
    if best.isNone: continue
    people.tell(people.game.managerNews(best.get, division))
    template manager: untyped = people.game.managers[best.get]
    manager.reputation = max(manager.reputation,
                             people.game.competitions[division].standard.reputationFor)

func noteHonor(world: World; manager: ManagerId; event: CareerEvent; division: CompetitionId) =
  world.noteInCareer(world.game, world.game.managers[manager].club.get,
                     CareerNote(event: event, competition: some(division)))

# What is kept of them

func winner(person: Player | Manager; club: ClubId): Winner =
  Winner(firstName: person.firstName, secondName: person.secondName, club: club)

func winner(world: World; player: PlayerId): Winner =
  ## With the club where he won.
  world.game.players[player].winner(world.findLastClub(player))

func keepEuropean(people: People; best: PlayerId) =
  ## Write down who the footballer of the year in Europe is, before anything else of this season.
  let season = some(people.game.season)
  if people.world.trophies.seasons.len == 0 or people.latest.season != season:
    people.world.trophies.seasons.insert AnnualAwards(season: season)
  people.latest.european = people.world.winner(best)

func keepHonors(people: People; country: Country; honors: Honors) =
  ## Write down who has won the awards of a country.
  var awards: CountryAwards
  for award, best in honors.players:
    if best.isSome: awards.players[award] = people.world.winner(best.get)
  for number, goals in honors.goals:
    var division: DivisionAwards
    let (scorer, manager) = (honors.topScorers[number], honors.managers[number])
    if scorer.isSome:
      division.topScorer = people.world.winner(scorer.get)
      division.goals = goals
    if manager.isSome:
      template person: untyped = people.game.managers[manager.get]
      division.manager = person.winner(person.club.get)
    awards.divisions.add division
  if honors.fairPlay.isSome: awards.fairPlay = honors.fairPlay.get
  people.latest.countries[country] = awards

# The awards

proc giveAnnualAwards*(people: People) =
  ## Choose who gets the awards of this season.
  var european: Option[PlayerId]
  for country in people.game.listPlayed:
    let divisions = people.world.readDivisions(country)
    let honors = people.game.chooseHonors(country, divisions,
                                          rewardsFouls = foulPlayAward in people.kept)
    if european.isNone: european = some(people.honorEuropean)
    people.honorPlayers(country, honors)
    people.honorManagers(country, honors, divisions)
    people.keepEuropean(european.get)
    people.keepHonors(country, honors)
    for i, division in people.game.leagues[country].divisions:
      if honors.managers[i].isSome:
        people.world.noteHonor(honors.managers[i].get, managerOfTheYear, division)

proc giveMonthlyAward(people: People; country: Country; number: int) =
  ## Choose the manager of the month in a division of a country.
  let world = people.world
  let division = world.game.leagues[country].divisions[number]
  let best = world.game.findManagerOfMonth(world.campaigns[division].entrants)
  if best.isNone: return
  template manager: untyped = world.game.managers[best.get]
  world.trophies.months[world.game.today.get.month][country][number] =
    some(MonthlyAward(manager: best.get, club: manager.club.get))
  world.noteHonor(best.get, managerOfTheMonth, division)
  if manager.human.isSome: people.display.tell(world.game.monthlyNews(best.get, division))

proc giveMonthlyAwards*(people: People) =
  ## Choose the managers of this month, and let everybody begin the next one without points.
  for country in people.game.listPlayed:
    if country.hasMonthlyAwards(people.game.today.get.month):
      for number in 0 ..< people.game.leagues[country].divisions.len:
        people.giveMonthlyAward(country, number)
  for manager in people.game.managers.items.mitems: manager.monthPoints = 0

proc showAnnualAwards*(people: People) =
  people.display.showAnnualAwards(people.game, people.world.listSeasonAwards)

proc showMonthlyAwards*(people: People) =
  people.display.showMonthlyAwards(people.game, people.world.listSeasonMonths)
