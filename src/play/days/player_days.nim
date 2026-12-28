## A day in the life of all players of a world: health, bans, contracts, wishes and loans, with the
## news about them. What a player's day leads to is settled before the next step begins.

import std/[options, tables]
import ../../sim/teams
import ../../sim/competitions/[eligibility, fixtures]
import ../../sim/countries/gatherings
import ../../sim/matches/permits
import ../../sim/players/[development, health_days, player_days, reports]
import ../../sim/start/profiles
import ../../sim/transfers/wishes
import ../../ui/[display, national_squads, report_texts]
import ../../world/bookkeeping
import ../doors
import everybody

const
  farAway = 50 ## days until a match; nobody looks further ahead
  europeanSpring = (month: 1, day: 15)
    ## when those may play in Europe whom their clubs had signed too late for the groups

type PlayerDays = ref object
  people: People
  doors: Doors
  help: HealthHelp
  daysToMatch: Table[ClubId, Option[int]] ## of each team, as it is asked for again and again

template game(days: PlayerDays): untyped = days.people.market.game

proc countDays(days: PlayerDays; team: ClubId): Option[int] =
  ## The days until the next match of a team.
  days.daysToMatch.withValue(team, known): return known[]
  let search = FixtureSearch(club: some(team))
  let found = search.findNext(days.game.today.get, forward, some(farAway), days.game,
                              days.people.world.fixturesOn)
  if found.fixture.isSome: result = some(found.days)
  days.daysToMatch[team] = result

func countDaysToSeason(days: PlayerDays; club: ClubId): Option[int] =
  ## The same for the next match that is no friendly, however far away it is.
  let search = FixtureSearch(club: some(club), isFriendly: some(false))
  let found = search.findNext(days.game.today.get, forward, none(int), days.game,
                              days.people.world.fixturesOn)
  if found.fixture.isSome: some(found.days) else: none(int)

func isAwayWithCountry(days: PlayerDays; id: PlayerId): bool =
  template player: untyped = days.game.players[id]
  let under21 = if player.callUp == inUnder21Team: days.game.findUnder21(player.nation.get)
                else: none(ClubId)
  days.game.isAwayWithCountry(id, under21, days.people.world.fixturesOn)

func findDuty(days: PlayerDays; nation: ClubId): Option[Duty] =
  ## The matches that a national team has to play soon, with its opponents and competitions by name.
  let gathering = days.game.findGathering(nation, days.people.world.fixturesOn)
  if gathering.task > replaceMissing: return none(Duty)
  some(Duty(matches: days.game.describe(gathering, nation),
            canReplace: gathering.task == replaceMissing))

proc openHelp(days: PlayerDays): HealthHelp =
  let world = days.people.world
  HealthHelp(
    others: Others(count: world.game.players.len,
                   look: proc (id: PlayerId): Profile = days.game.profile(id)),
    countDaysToMatch: proc (team: ClubId): Option[int] =
      {.cast(noSideEffect).}: days.countDays(team), # it only remembers the answer
    countDaysToSeason: proc (club: ClubId): Option[int] = days.countDaysToSeason(club),
    isAwayWithCountry: proc (player: PlayerId): bool = days.isAwayWithCountry(player),
    findDuty: proc (nation: ClubId): Option[Duty] = days.findDuty(nation))

proc letIn(days: PlayerDays) =
  ## Let all play in Europe who came too late for the groups.
  for id, competition in days.game.competitions:
    if competition.kind != european: continue
    for annals in days.people.world.playerAnnals.items.mitems:
      template own: untyped = annals.eligibilities[int(id)]
      if own == waitsForQuarterFinal: own = isFree

proc tell(days: PlayerDays; id: PlayerId; step: DayStep; report: Report): bool =
  ## Let a person read a report. Returns the answer, if it is a question.
  let people = days.people
  var page = days.game.write(report)
  days.doors.isDealing = step == wishStep # so nobody can decide about him meanwhile
  defer: days.doors.isDealing = false
  result = false
  if report.kind == asksToLeave:
    page.player = some(id)
    people.whileOthersAct: result = people.display.confirm(page)
  else: people.whileOthersAct: people.display.tell(page)

proc follow(days: PlayerDays; id: PlayerId; aftermath: Aftermath) =
  ## Do what comes after a report. Some of it is for the transfer market. That has no news about it:
  ## people hear of transfers between clubs, and nobody gets the player here but his own reserves.
  let people = days.people
  template market: untyped = people.market
  case aftermath
  of nothingFollows: discard
  of accepts, refuses: market.takeAnswer(id, aftermath == accepts, people.random)
  of isReleased: market.release(id, days.game.freeTransfer.get, people.books)
  of returnsFromLoan: market.endLoan(id, people.books)
  of joinsReserves: market.moveToReserves(id, people.books, people.random)

proc settle(days: PlayerDays; id: PlayerId; step: DayStep; outcome: Outcome) =
  ## Tell of what has happened, and let happen what follows.
  var outcome = outcome
  if outcome.report.isSome:
    let report = outcome.report.get
    let isAllowed = days.tell(id, step, report)
    if report.kind == asksToLeave:
      outcome = answer(id, report.team, isAllowed)
      discard days.tell(id, step, outcome.report.get)
  days.follow(id, outcome.aftermath)

proc live(days: PlayerDays; id: PlayerId; misjudged: set[Misjudgement]) =
  ## Let a player live his day. What is `misjudged` stays wrong.
  let people = days.people
  for step in DayStep:
    if people.market.player(id).isIdle(step): continue
    days.settle(id, step, people.market.takeStep(id, step, days.help, misjudged, people.random))

proc swapAbilities(days: PlayerDays) =
  ## At the end of the day.
  let pair = days.game.drawSwap(days.help.others, days.people.random)
  if pair.isNone: return
  let (one, other) = (pair.get[0], pair.get[1])
  swap(days.game.players[one].ability, days.game.players[other].ability)

proc letPlayersLive*(people: People; doors: Doors) =
  ## Let everybody live today.
  let days = PlayerDays(people: people, doors: doors)
  days.help = days.openHelp
  people.onNewMarket:
    let today = people.market.today
    if (today.month, today.day) == europeanSpring: days.letIn
    for number in 0 ..< days.help.others.count: # not those who are made up for a while
      days.live(PlayerId(number), people.misjudged)
    days.swapAbilities
