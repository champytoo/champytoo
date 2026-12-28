## What clubs have done this season, and the best that they ever did.

import ../sim/teams
import ../sim/clubs/[best_seasons, club_history]
import ../sim/competitions/fixtures
import ../ui/record_news
import bookkeeping, news, worlds

const
  seasonsWithoutNews = 2 ## at first almost everything is a record
  mostPastSeasons = shownSeasons - 1

func nameOf*(world: World; number: int): string = world.names.names[number].text
  ## The name with this number in the book of names.

func readHolder(world: World; names: HolderNames): string =
  ## The whole name.
  let (first, second) = (world.nameOf(names.first), world.nameOf(names.second))
  if first == "": second else: first & " " & second

func isSeasonOver(world: World; id: ClubId): bool =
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

func noteBest*(world: World; id: ClubId; news: News) =
  ## See what a club has done better in this season than ever, for the person who leads it.
  template game: untyped = world.game
  var best = world.readBest(id)
  let records = best.note(world.readSeason(id), SeasonFacts(
    isOver: world.isSeasonOver(id), matchesPlayed: game.clubs[id].matchesPlayed))
  world.storeBest(id, best)
  if not game.isLedByHuman(id) or game.seasonsBegun <= seasonsWithoutNews: return
  for kind in records:
    let names = best.holderOf(kind)
    let holder = if names.isSome: world.readHolder(names.get) else: ""
    news.add game.tellRecord(id, best, kind, holder)

func closeSeason*(world: World; id: ClubId) =
  ## Put this season before the others of a club, and begin a new one.
  template annals: untyped = world.clubAnnals[id]
  annals.past.insert world.readSeason(id).toPage
  if annals.past.len > mostPastSeasons: annals.past.setLen(mostPastSeasons)
  annals.season = emptyPage()
  template club: untyped = world.game.clubs[id]
  club.newest = LeaguePlace(season: noYear)
  (club.dearestPurchase, club.dearestSale) = (FeeRecord(), FeeRecord())
