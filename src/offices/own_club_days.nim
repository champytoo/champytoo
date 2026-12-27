## What the days bring to the clubs of a world.

import std/[options, sequtils, sets]
import ../mode/[club_days, squad_plans]
import ../sim/[eligibility, profiles]
import ../ui/[deadline_news, display]
import ../world/[bookkeeping, record_books]
import own_people

const firstWithTable = CompetitionId(0)

type OwnClubDays = ref object of ClubDays
  people: OwnPeople
  players: seq[PlayerId] ## of the club in its unseen week
  told: HashSet[ClubId] ## the countries of which the news was told today

proc planAllSquads*(people: OwnPeople) =
  ## Let all clubs think about whom to sell and to buy.
  var planned = 0
  proc tellWhoIsBusy(club: ClubId) =
    if planned mod clubsPerPage == 0:
      people.offMarket: people.display.showBusy(tellPlanning(club))
    inc planned
  people.onNewMarket:
    people.market.planAllSquads(people.books.releaser, people.random, tellWhoIsBusy)

template world(days: OwnClubDays): World = days.people.world

method game(days: OwnClubDays): var Game = days.world.game

method random(days: OwnClubDays): var Random = days.world.random

method findPlace(days: OwnClubDays; club: ClubId): Option[TablePlace] =
  days.world.findStanding(club)

func countMatches(world: World; club: ClubId): int =
  ## How many matches each team of a club's division plays. For a club that is in no table the
  ## original looks at the first one that there is, of a European cup.
  let division = world.game.clubs[club].division
  let hasTable = division.isSome and world.campaigns[division.get].tables.len > 0
  world.campaigns[if hasTable: division.get else: firstWithTable].tables[0].matches

method readWeek(days: OwnClubDays; club: ClubId): Week =
  Week(crowds: days.world.clubAnnals[club].season.records.crowds,
       matches: days.world.countMatches(club))

method store(days: OwnClubDays; club: ClubId) = discard ## All of it is where it belongs.

method noteBest(days: OwnClubDays; club: ClubId) =
  let news = News()
  days.world.noteBest(club, news)
  news.show(days.people.display)

method openWeek(days: OwnClubDays; club: ClubId): UnseenWeek =
  let premier = days.world.game.famous[englishPremier]
  let others = Others(count: days.world.game.players.len,
                      look: proc (id: PlayerId): Profile = days.week.game.profile(id))
  result = UnseenWeek(club: club, others: others)
  days.players = toSeq(days.world.game.clubs[club].squadPlayers)
  for player in days.players:
    let annals {.cursor.} = days.world.playerAnnals[player]
    result.habits.add annals.habits
    result.cameTooLate.add annals.eligibilities[int(premier)] == waitsForNextSeason

method storeWeek(days: OwnClubDays) =
  for place, habits in days.week.habits:
    days.world.playerAnnals[days.players[place]].habits = habits

method planAllSquads(days: OwnClubDays) = days.people.planAllSquads

method wasTold(days: OwnClubDays; country: ClubId): bool = country in days.told

method noteTold(days: OwnClubDays; country: ClubId) = days.told.incl country

method tell(days: OwnClubDays; country: ClubId; news: DeadlineNews) =
  days.people.display.tell(days.world.game.tellDeadline(country, news))

method stopGoingOn(days: OwnClubDays) = days.world.plan.waitsForPlayer = true

proc newClubDays(people: OwnPeople): OwnClubDays = OwnClubDays(people: people)

proc letClubsLive*(people: OwnPeople) =
  ## Let today pass for all clubs.
  people.newClubDays.passDay

proc tellDeadlines*(people: OwnPeople) =
  people.newClubDays.tellDeadlines(forgetsReopening = forgottenReopening in people.mistakes)
