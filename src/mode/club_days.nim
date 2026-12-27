## What the days bring to clubs: their money, matches that nobody sees, plans for the next season,
## and the news of when players may change clubs.

import std/options
import ../sim/[calendar, club_weeks, deadlines, games, random, squad_changes, squads, teams,
               transfer_windows, unseen_matches, wage_limits]
export club_weeks, deadlines, games, random, squads, unseen_matches, wage_limits

type ClubDays* = ref object of RootObj
  ## Those who have the clubs and their books.
  week*: UnseenWeek ## of the club whose matches are made up right now

const
  planningDays = 25 .. 31 ## of May, on the Monday
  monthsWithoutMatches = 6 .. 8

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to run the clubs")

method game*(days: ClubDays): var Game {.base, gcsafe.} = fail()

method random*(days: ClubDays): var Random {.base, gcsafe.} = fail()

method findPlace*(days: ClubDays; club: ClubId): Option[TablePlace] {.base, gcsafe.} =
  ## Where a club is in its division.
  fail()

method readWeek*(days: ClubDays; club: ClubId): Week {.base, gcsafe.} =
  ## Who has come to its matches, and how many of them there are.
  fail()

method store*(days: ClubDays; club: ClubId) {.base, gcsafe.} =
  ## Keep what has changed in a club.
  fail()

method noteBest*(days: ClubDays; club: ClubId) {.base, gcsafe.} =
  ## See what a club has done better than ever, for the person who leads it.
  fail()

method openWeek*(days: ClubDays; club: ClubId): UnseenWeek {.base, gcsafe.} =
  ## All that a week needs besides the game: the habits of the players and who may play.
  fail()

method storeWeek*(days: ClubDays) {.base, gcsafe.} =
  ## Keep what has become of the players of the club, and of those who have changed with them.
  fail()

method planAllSquads*(days: ClubDays) {.base, gcsafe.} =
  ## Let all clubs think about whom to sell and whom to buy.
  fail()

method wasTold*(days: ClubDays; country: ClubId): bool {.base, gcsafe.} =
  ## Has somebody heard the news of a country today?
  fail()

method tell*(days: ClubDays; country: ClubId; news: DeadlineNews) {.base, gcsafe.} = fail()

method noteTold*(days: ClubDays; country: ClubId) {.base, gcsafe.} = fail()

method stopGoingOn*(days: ClubDays) {.base, gcsafe.} =
  ## Open the main menu today.
  fail()

proc keepAccounts(days: ClubDays; id: ClubId) =
  ## The money of a club, and how good its squad is.
  template game: untyped = days.game
  let today = game.today.get
  game.clubs[id].adjustWageLimit(game.affordableWage(id, days.findPlace(id)))
  if game.weekday == sunday:
    game.rateSquad(id)
    game.payWeek(id, days.readWeek(id), days.random)
  if today.day == monthDays(today.year, today.month):
    game.clubs[id].closeMonth(game.isPlayed(id))
  days.store(id)

func hasUnseenMatches(game: Game; id: ClubId): bool =
  game.isReal(id) and not game.isNational(id) and not game.isPlayed(id) and
    game.clubs[id].squadSize > 0 and game.weekday == sunday and
    game.today.get.month notin monthsWithoutMatches

proc makeUpMatches(days: ClubDays; id: ClubId) =
  ## Let the players of a club have a week that nobody sees.
  days.week = days.openWeek(id)
  days.week.random = days.random
  swap(days.week.game, days.game)
  days.week.passWeek
  swap(days.week.game, days.game)
  days.random = days.week.random
  for exchange in days.week.exchanges:
    days.game.players[exchange.player].ability = exchange.ability
  days.storeWeek

proc passDay*(days: ClubDays) =
  ## Everything about clubs that happens each day, one after the other.
  template game: untyped = days.game
  let today = game.today.get
  for number in 0 ..< game.clubs.len:
    let id = ClubId(number)
    let isNational = game.isNational(id)
    if not isNational and game.isReal(id): days.keepAccounts(id)
    if game.isLedByHuman(id): days.noteBest(id)
    if isNational:
      game.clubs[id].bidInterval = game.countBidInterval(id, today)
      days.store(id)
    if game.hasUnseenMatches(id): days.makeUpMatches(id)
  if today.month == 5 and today.day in planningDays and game.weekday == monday:
    days.planAllSquads

proc tellDeadlines*(days: ClubDays; forgetsReopening: bool) =
  ## Tell every person who leads a club of the deadlines in its country, once for each country.
  ## `forgetsReopening` keeps a mistake, see `findDeadlineNews`.
  template game: untyped = days.game
  for number in 0 ..< game.clubs.len:
    let id = ClubId(number)
    if game.isNational(id) or not game.isLedByHuman(id): continue
    let country = game.clubs[id].nation.get
    if days.wasTold(country): continue
    let news = game.findDeadlineNews(country, forgetsReopening)
    if news == some(lastDay): days.stopGoingOn
    if news.isSome: days.tell(country, news.get)
    days.noteTold(country)
