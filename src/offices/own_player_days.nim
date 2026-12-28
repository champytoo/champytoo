## A day in the life of all players of a world.

import std/[options, tables]
import ../mode/player_days
import ../sim/[eligibility, fixtures, gatherings, permits, profiles, teams]
import ../ui/report_texts
import ../world/bookkeeping
import doors, own_people

const farAway = 50 ## days until a match; nobody looks further ahead

type OwnPlayerDays = ref object of PlayerDays
  doors: Doors
  daysToMatch: Table[ClubId, Option[int]] ## of each team, as it is asked for again and again

template own(days: OwnPlayerDays): OwnPeople = OwnPeople(days.people)

template game(days: OwnPlayerDays): Game = days.people.market.game

proc countDays(days: OwnPlayerDays; team: ClubId): Option[int] =
  ## The days until the next match of a team.
  days.daysToMatch.withValue(team, known): return known[]
  let search = FixtureSearch(club: some(team))
  let found = search.findNext(days.game.today.get, forward, some(farAway), days.game,
                              days.own.world.fixturesOn)
  if found.fixture.isSome: result = some(found.days)
  days.daysToMatch[team] = result

func countDaysToSeason(days: OwnPlayerDays; club: ClubId): Option[int] =
  ## The same for the next match that is no friendly, however far away it is.
  let search = FixtureSearch(club: some(club), isFriendly: some(false))
  let found = search.findNext(days.game.today.get, forward, none(int), days.game,
                              days.own.world.fixturesOn)
  if found.fixture.isSome: some(found.days) else: none(int)

func isAwayWithCountry(days: OwnPlayerDays; id: PlayerId): bool =
  template player: untyped = days.game.players[id]
  let under21 = if player.callUp == inUnder21Team: days.game.findUnder21(player.nation.get)
                else: none(ClubId)
  days.game.isAwayWithCountry(id, under21, days.own.world.fixturesOn)

func findDuty(days: OwnPlayerDays; nation: ClubId): Option[Duty] =
  days.game.findDuty(days.game.findGathering(nation, days.own.world.fixturesOn), nation)

proc openHelp(days: OwnPlayerDays): HealthHelp =
  let world = days.own.world
  HealthHelp(
    others: Others(count: world.game.players.len,
                   look: proc (id: PlayerId): Profile = days.game.profile(id)),
    countDaysToMatch: proc (team: ClubId): Option[int] =
      {.cast(noSideEffect).}: days.countDays(team), # it only remembers the answer
    countDaysToSeason: proc (club: ClubId): Option[int] = days.countDaysToSeason(club),
    isAwayWithCountry: proc (player: PlayerId): bool = days.isAwayWithCountry(player),
    findDuty: proc (nation: ClubId): Option[Duty] = days.findDuty(nation))

method store(days: OwnPlayerDays; player: PlayerId; outcome: Outcome) = discard
  ## All of it is where it belongs.

method letIn(days: OwnPlayerDays) =
  for id, competition in days.game.competitions:
    if competition.kind != european: continue
    for annals in days.own.world.playerAnnals.items.mitems:
      template own: untyped = annals.eligibilities[int(id)]
      if own == waitsForQuarterFinal: own = isFree

method tell(days: OwnPlayerDays; place: DayPlace; report: Report; aftermath: Aftermath): bool =
  var page = days.game.write(report)
  let people = days.own
  days.doors.isDealing = place.step == wishStep # so nobody can decide about him meanwhile
  defer: days.doors.isDealing = false
  result = false
  if report.isQuestion:
    page.player = some(place.player)
    people.whileOthersAct: result = people.display.confirm(page)
  else: people.whileOthersAct: people.display.tell(page)

template moveSomebody(days: OwnPlayerDays; rule: untyped) =
  ## Let a player come or go, with the news about it.
  rule
  days.own.whileOthersAct: days.own.showNews

method release(days: OwnPlayerDays; player: PlayerId) =
  days.moveSomebody:
    days.people.market.release(player, days.game.freeTransfer.get, days.own.books)

method endLoan(days: OwnPlayerDays; player: PlayerId) =
  days.moveSomebody: days.people.market.endLoan(player, days.own.books)

method moveToReserves(days: OwnPlayerDays; player: PlayerId) =
  days.moveSomebody:
    days.people.market.moveToReserves(player, days.own.books, days.people.random)

proc letPlayersLive*(people: OwnPeople; doors: Doors) =
  ## Let everybody live today.
  let days = OwnPlayerDays(people: people, doors: doors,
                           forgetsPrime: forgottenPrime in people.mistakes)
  days.help = days.openHelp
  people.onNewMarket: days.passDay
