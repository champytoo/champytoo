## What the days bring to the clubs of a world: their money, matches that nobody sees, plans for the
## next season, and the news of when players may change clubs.

import std/[options, sequtils, sets]
import ../everybody
import ../../sim/[calendar, teams]
import ../../sim/clubs/club_years
import ../../sim/matches/[permits, unseen_matches]
import ../../sim/players/profiles
import ../../sim/teams/squads
import ../../sim/transfers/[market, squad_planning, transfer_windows, wages]
import ../../ui/[competition_news, display, languages]
import ../../world/[bookkeeping, record_books]

export market, squad_planning

const clubsPerPage* = 20 ## A page about who is busy takes longer than a club does.

func tellPlanning*(club: ClubId): Message = Message(team: club, title: tr"Shortlisting")

const
  firstWithTable = CompetitionId(0)
  planningDays = 25 .. 31 ## of May, on the Monday
  monthsWithoutMatches = 6 .. 8

proc letClubsPlan*(people: People) =
  ## Let all clubs think about whom to sell and to buy.
  var planned = 0
  proc tellWhoIsBusy(club: ClubId) =
    if planned mod clubsPerPage == 0:
      people.offMarket: people.display.showBusy(tellPlanning(club))
    inc planned
  people.onNewMarket:
    people.market.planAllSquads(people.books.releaser, people.random, tellWhoIsBusy)

func countMatches(world: World; club: ClubId): int =
  ## How many matches each team of a club's division plays. For a club that is in no table the
  ## original looks at the first one that there is, of a European cup.
  let division = world.game.clubs[club].division
  let hasTable = division.isSome and world.campaigns[division.get].tables.len > 0
  world.campaigns[if hasTable: division.get else: firstWithTable].tables[0].matches

proc keepAccounts(world: World; id: ClubId; kept: set[Bug]) =
  ## The money of a club, and how good its squad is.
  template game: untyped = world.game
  let today = game.today.get
  game.clubs[id].adjustWageLimit(game.affordableWage(id, world.findStanding(id), kept))
  if game.weekday == sunday:
    game.rateSquad(id)
    let week = Week(crowds: world.clubAnnals[id].season.records.crowds,
                    matches: world.countMatches(id))
    game.payWeek(id, week, world.random)
  if today.day == monthDays(today.year, today.month):
    game.clubs[id].closeMonth(game.isPlayed(id))

func hasUnseenMatches(game: Game; id: ClubId): bool =
  game.isReal(id) and not game.isNational(id) and not game.isPlayed(id) and
    game.clubs[id].squadSize > 0 and game.weekday == sunday and
    game.today.get.month notin monthsWithoutMatches

proc makeUpMatches(world: World; id: ClubId) =
  ## Let the players of a club have a week that nobody sees.
  let premier = world.game.famous[englishPremier]
  let players = toSeq(world.game.clubs[id].squadPlayers)
  let others = Others(count: world.game.players.len,
                      look: proc (id: PlayerId): Profile = world.game.profile(id))
  var week = UnseenWeek(club: id, others: others)
  for player in players:
    let annals {.cursor.} = world.playerAnnals[player]
    week.habits.add annals.habits
    week.cameTooLate.add annals.eligibilities[int(premier)] == waitsForNextSeason
  world.game.passWeek(week, world.random)
  for place, habits in week.habits: world.playerAnnals[players[place]].habits = habits

proc letClubsLive*(people: People) =
  ## Let today pass for all clubs, one after the other.
  let world = people.world
  template game: untyped = world.game
  let today = game.today.get
  for id in game.clubs.ids:
    let isNational = game.isNational(id)
    if not isNational and game.isReal(id): world.keepAccounts(id, people.kept)
    if game.isLedByHuman(id):
      let news = News()
      world.noteBest(id, news)
      news.show(people.display)
    if isNational: game.clubs[id].bidInterval = game.countBidInterval(id, today)
    if game.hasUnseenMatches(id): world.makeUpMatches(id)
  if today.month == 5 and today.day in planningDays and game.weekday == monday:
    people.letClubsPlan

proc tellDeadlines*(people: People) =
  ## Tell every person who leads a club of the deadlines in its country, once for each country.
  template game: untyped = people.world.game
  var told: HashSet[ClubId]
  for id in game.clubs.ids:
    if game.isNational(id) or not game.isLedByHuman(id): continue
    let country = game.clubs[id].nation.get
    if told.containsOrIncl(country): continue
    let news = game.findDeadlineNews(country, silentReopening in people.kept)
    if news == some(lastDay): people.world.plan.waitsForPlayer = true
    if news.isSome: people.display.tell(game.tellDeadline(country, news.get))
