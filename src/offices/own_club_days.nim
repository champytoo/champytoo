## What the days bring to the clubs of a world.

import std/[options, sets]
import ../mode/[club_days, squad_plans]
import ../sim/[eligibility, profiles]
import ../ui/[deadline_news, display]
import ../world/record_books
import own_people

const firstWithTable = CompetitionId(0)

type OwnClubDays = ref object of ClubDays
  people: OwnPeople
  before: seq[tuple[id: PlayerId, profile: Profile]]
    ## how the players of the club in its unseen week were when that began
  told: HashSet[ClubId] ## the countries of which the news was told today

template world(days: OwnClubDays): World = days.people.world

method game(days: OwnClubDays): var Game = days.world.game

method random(days: OwnClubDays): var Random = days.world.random

method findPlace(days: OwnClubDays; club: ClubId): Option[TablePlace] =
  let division = days.world.game.clubs[club].division
  if division.isNone: return
  let campaign {.cursor.} = days.world.campaigns[division.get]
  let found = campaign.findPlace(club)
  if found.isNone: return
  let table {.cursor.} = campaign.tables[found.get.group]
  let annals {.cursor.} = days.world.clubAnnals[club]
  some(TablePlace(matches: table.matches, played: table.lines[found.get.place].played,
                  place: found.get.place, expected: annals.expectedPlaces[int(division.get)]))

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

func look(days: OwnClubDays; id: PlayerId): Profile =
  ## Somebody as he was before the week, which is not over yet.
  for (player, profile) in days.before:
    if player == id: return profile
  days.week.game.profile(id)

method openWeek(days: OwnClubDays; club: ClubId): UnseenWeek =
  let premier = days.world.game.famous[englishPremier]
  result = UnseenWeek(club: club, others: Others(
    count: days.world.game.players.len, look: proc (id: PlayerId): Profile = days.look(id)))
  days.before.setLen(0)
  for player in days.world.game.clubs[club].squadPlayers:
    let annals {.cursor.} = days.world.playerAnnals[player]
    result.habits.add annals.habits
    result.cameTooLate.add annals.eligibilities[int(premier)] == waitsForNextSeason
    days.before.add (player, days.world.game.profile(player))

method storeWeek(days: OwnClubDays) =
  for place, habits in days.week.habits:
    days.world.playerAnnals[days.before[place].id].habits = habits

method planAllSquads(days: OwnClubDays) =
  let people = days.people
  var planned = 0
  proc tellWhoIsBusy(club: ClubId) =
    if planned mod clubsPerPage == 0:
      people.offMarket: people.display.showBusy(tellPlanning(club))
    inc planned
  people.onNewMarket:
    people.market.planAllSquads(people.books.releaser, people.random, tellWhoIsBusy)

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
