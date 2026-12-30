## The books of a season: what clubs and players have done, and how a new season is begun.

import std/sequtils
import ../sim/[bugs, calendar, football_year, teams]
import ../sim/clubs/club_history
import ../sim/competitions/[fixtures, standings]
import ../ui/records
import bookkeeping, worlds

# --- Record books ---
# What clubs have done this season, and the best that they ever did.

const
  seasonsWithoutNews = 2 ## at first almost everything is a record
  mostPastSeasons = shownSeasons - 1

func nameOf*(world: World; number: int): string = world.names.names[number].text
  ## The name with this number in the book of names.

func readHolder(world: World; names: HolderNames): string =
  ## The whole name.
  let (first, second) = (world.nameOf(names.first), world.nameOf(names.second))
  if first == "": second else: first & " " & second

func isSeasonOver*(world: World; id: ClubId): bool =
  ## Has a team no more matches but friendly ones?
  let search = FixtureSearch(club: some(id), isFriendly: some(false))
  search.findNext(world.game.today.get, forward, none(int), world.game,
                  world.fixturesOn).fixture.isNone

func readSeason*(world: World; id: ClubId): SeasonBook =
  ## All that a club has to show for this season so far.
  template club: untyped = world.game.clubs[id]
  result = world.clubAnnals[id].season.toBook
  result.league.season = if club.newest.season == noYear: none(int) else: some(club.newest.season)
  result.league.division = club.newest.division
  result.league.position = club.newest.place
  result.dearestPurchase = club.dearestPurchase
  result.dearestSale = club.dearestSale

func storeSeason*(world: World; id: ClubId; book: SeasonBook) =
  ## Keep what matches have changed in the book of this season.
  world.clubAnnals[id].season = book.toPage
  world.clubAnnals[id].leaveToClub

func readBest*(world: World; id: ClubId): SeasonBook =
  ## The same for all seasons.
  result = world.clubAnnals[id].best.toBook
  result.dearestPurchase.fee = world.game.clubs[id].transferRecord

func storeBest(world: World; id: ClubId; best: SeasonBook) =
  world.clubAnnals[id].best = best.toPage
  world.clubAnnals[id].leaveToClub
  world.game.clubs[id].transferRecord = best.dearestPurchase.fee

func includeSeason(world: World; id: ClubId; best: var SeasonBook): set[RecordKind] =
  ## Let this season count for the best of all, and return what is new.
  best.note(world.readSeason(id), SeasonFacts(isOver: world.isSeasonOver(id),
                                              matchesPlayed: world.game.clubs[id].matchesPlayed))

func readBestSoFar*(world: World; id: ClubId): SeasonBook =
  ## The best of all seasons, with what the club has done today and nobody has noted yet.
  result = world.readBest(id)
  discard world.includeSeason(id, result)

func noteBest*(world: World; id: ClubId; news: News) =
  ## See what a club has done better in this season than ever, for the person who leads it.
  template game: untyped = world.game
  var best = world.readBest(id)
  let records = world.includeSeason(id, best)
  world.storeBest(id, best)
  if not game.isLedByHuman(id) or game.seasonsBegun <= seasonsWithoutNews: return
  for kind in records:
    let names = best.holderOf(kind)
    let holder = if names.isSome: world.readHolder(names.get) else: ""
    news.add game.tellRecord(id, best, kind, holder)

func closeSeason*(world: World; id: ClubId) =
  ## Put this season before the others of a club, and begin a new one.
  template annals: untyped = world.clubAnnals[id]
  annals.past.insert world.readSeason(id).toPage.inBytes
  if annals.past.len > mostPastSeasons: annals.past.setLen(mostPastSeasons)
  annals.season = emptyPage()
  template club: untyped = world.game.clubs[id]
  club.newest = LeaguePlace(season: noYear)
  (club.dearestPurchase, club.dearestSale) = (FeeRecord(), FeeRecord())

# --- Season records ---
# What players have done this season, looked up in their careers.

func readLeagueSeasons(world: World; league: CompetitionId; kept: set[Bug]): seq[PlayerSeason] =
  ## What everybody has done in a league, for whichever of its clubs. With `changedByLooking` the
  ## season of each player at his present club is counted anew.
  let teams = world.campaigns[league].entrants
  result = @[]
  for id in world.game.players.ids:
    if world.playerAnnals[id].eligibilities[int(league)] == isFree: continue
    let career = world.careerNow(id)
    result.add (id, career.sumSeason(world.game.season, teams))
    if changedByLooking in kept:
      template player: untyped = world.game.players[id]
      player.season = career.sumSeason(world.game.season, [player.playsFor])

func readSeasons*(world: World; competition: CompetitionId;
                  kept: set[Bug] = {}): seq[PlayerSeason] =
  ## What everybody has done in a competition.
  let kind = world.game.competitions[competition].kind
  if kind == league: world.readLeagueSeasons(competition, kept)
  else: world.game.listOutsideLeagues(kind)

func countTooFew*(world: World; competition: CompetitionId): int =
  ## So many games are too few there for an average rating.
  let tables = world.campaigns[competition].tables
  let leaderGames = if tables.len == 0 or tables[0].lines.len == 0: 0
                    else: world.game.clubs[tables[0].lines[0].club].matchesPlayed
  tooFewGames(world.game.competitions[competition].kind, leaderGames)

# --- Season awards ---
# The awards of each season, as the pages about them want them.

func listSeasonAwards*(world: World): seq[AnnualAwards] =
  ## Those of this season and of the ones before, the latest first; a season without awards has an
  ## empty place for each of them.
  var nothing: AnnualAwards
  for country, league in world.game.leagues:
    if league.isPlayed: nothing.countries[country].divisions.setLen(league.divisions.len)
  result = @[]
  for yearsAgo in 0 ..< shownSeasons:
    var awards = nothing
    for given in world.trophies.seasons:
      if given.season == some(world.game.season - yearsAgo): awards = given
    result.add awards

func forgetOldAwards*(world: World) =
  ## At the end of a season, keep only the awards that will still be shown in the next one.
  let first = world.game.season + 2 - shownSeasons
  world.trophies.seasons.keepItIf(it.season.isSome and it.season.get >= first)

# --- European ratings ---
# How good the clubs of each country are in Europe, season after season.

func closeEuropeanSeason*(world: World) =
  ## Rate the countries of Europe by the season that is over, and begin a new one.
  template game: untyped = world.game
  var latest: List[ClubId, EuropeanSeason]
  for annals in world.clubAnnals.items: latest.add annals.europeanSeasons[0]
  for (country, rating) in game.rateCountries(latest):
    var history: History[int]
    history[0] = game.clubs[country].europeanPoints
    for year in 1 .. pointYears: history[year] = world.clubAnnals[country].europeanPoints[year]
    history = history.followedBy(rating)
    game.clubs[country].europeanPoints = history[0]
    for year in 1 .. pointYears: world.clubAnnals[country].europeanPoints[year] = history[year]
  for annals in world.clubAnnals.items.mitems:
    annals.europeanSeasons = annals.europeanSeasons.followedBy(EuropeanSeason())

# --- New season ---
# What a world begins a new season with: an empty calendar, and nothing counts any more of what
# players, managers and clubs did in the last one.

proc clearCalendar(world: World) =
  ## Forget what was planned and reported in the last season.
  template game: untyped = world.game
  game.season = game.today.get.year
  game.isCloseSeason = false
  game.daysPlayed = 0
  world.calendar = Calendar()
  reset world.reports
  world.reportsBefore.items = @[]
  for month in world.trophies.months.mitems:
    for awards in month.mitems:
      for award in awards.mitems: reset award

func clearBooks(club: var Club; formPerMatch: int) =
  ## The last matches at home and away count like those that the form was reckoned from.
  for match in 0 .. high(Form):
    club.homeForm[match] = -formPerMatch
    club.awayForm[match] = -formPerMatch
  club.cancelledFriendlies = 0
  club.borrowedThisSeason = 0
  club.lastSeason = club.thisSeason
  reset club.thisSeason

proc prepareSeason*(world: World) =
  ## Do all of it, but for the squads of countries.
  template game: untyped = world.game
  world.clearCalendar
  for id in game.players.ids:
    game.players[id].beginSeason(world.random)
    reset world.playerAnnals[id].eligibilities
  for manager in game.managers.items.mitems:
    manager.points = 0
    manager.monthPoints = 0
  for id in game.clubs.ids:
    let formPerMatch = game.formPerMatch(id)
    game.clubs[id].beginSeason(formPerMatch)
    game.clubs[id].clearBooks(formPerMatch)
