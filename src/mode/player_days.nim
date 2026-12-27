## A day in the life of all players: health, bans, contracts, wishes and loans, with the news about
## them. What a player's day leads to is settled before the next step begins.

import std/options
import ../sim/[development, gatherings, health_days, player_days, reports, wishes]
import ../ui/[display, national_squads]
import people
export display, health_days, people, reports

type
  DayPlace* = object
    ## A step of somebody's day.
    player*: PlayerId
    step*: DayStep
  PlayerDays* = ref object of RootObj
    ## Those who know what the rules ask, and keep what they change.
    people*: People
    help*: HealthHelp
    forgetsPrime*: bool ## when it is judged how good somebody is

const europeanSpring = (month: 1, day: 15)
  ## when those may play in Europe whom their clubs had signed too late for the groups

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to live")

method store*(days: PlayerDays; player: PlayerId; outcome = Outcome()) {.base, gcsafe.} =
  ## Keep all that has changed since the player before.
  fail()

method letIn*(days: PlayerDays) {.base, gcsafe.} =
  ## Let all play in Europe who came too late for the groups.
  fail()

method tell*(days: PlayerDays; place: DayPlace; report: Report; aftermath: Aftermath): bool
    {.base, gcsafe.} =
  ## Let a person read a report. Returns the answer, if it is a question.
  fail()

method release*(days: PlayerDays; player: PlayerId) {.base, gcsafe.} =
  ## Let a player go, to look for another club.
  fail()

method endLoan*(days: PlayerDays; player: PlayerId) {.base, gcsafe.} = fail()

method moveToReserves*(days: PlayerDays; player: PlayerId) {.base, gcsafe.} = fail()

func findDuty*(game: Game; gathering: Gathering; nation: ClubId): Option[Duty] =
  ## The matches that a national team has to play soon, with its opponents and competitions by name.
  if gathering.task > replaceMissing: return none(Duty)
  some(Duty(matches: game.describe(gathering, nation),
            canReplace: gathering.task == replaceMissing))

func isQuestion*(report: Report): bool = report.kind == asksToLeave

proc follow(days: PlayerDays; id: PlayerId; aftermath: Aftermath) =
  ## Do what comes after a report. Some of it is for the transfer market.
  case aftermath
  of nothingFollows: discard
  of accepts, refuses:
    days.people.market.takeAnswer(id, aftermath == accepts, days.people.random)
  of isReleased: days.release(id)
  of returnsFromLoan: days.endLoan(id)
  of joinsReserves: days.moveToReserves(id)

proc settle*(days: PlayerDays; id: PlayerId; aftermath: Aftermath) =
  ## Let happen what follows from something that everybody knows by now.
  days.follow(id, aftermath)
  days.store(id)

proc settleAnswer*(days: PlayerDays; place: DayPlace; club: ClubId; isAllowed: bool) =
  ## Tell a player whether he may leave.
  let outcome = answer(place.player, club, isAllowed)
  discard days.tell(place, outcome.report.get, outcome.aftermath)
  days.settle(place.player, outcome.aftermath)

proc settle(days: PlayerDays; place: DayPlace; outcome: Outcome) =
  ## Tell of what has happened, and let happen what follows.
  if outcome.report.isSome:
    let report = outcome.report.get
    let isAllowed = days.tell(place, report, outcome.aftermath)
    if report.isQuestion:
      days.settleAnswer(place, report.team, isAllowed)
      return
  days.settle(place.player, outcome.aftermath)

proc live(days: PlayerDays; id: PlayerId; first = DayStep.low) =
  ## Let a player live his day, from a step on.
  for step in first .. DayStep.high:
    if days.people.market.player(id).isIdle(step): continue
    let outcome = days.people.market.takeStep(id, step, days.help, days.forgetsPrime,
                                              days.people.random)
    if outcome == Outcome(): continue
    days.store(id, outcome)
    days.settle(DayPlace(player: id, step: step), outcome)
  days.store(id)

proc swapAbilities(days: PlayerDays) =
  ## At the end of the day.
  let pair = days.people.market.game.drawSwap(days.help.others, days.people.random)
  if pair.isNone: return
  template players: untyped = days.people.market.game.players
  swap(players[pair.get[0]].ability, players[pair.get[1]].ability)
  for id in pair.get: days.store(id)

proc goOn*(days: PlayerDays; start: DayPlace) =
  ## Let everybody live their day, from a step of somebody's on.
  for number in int(start.player) ..< days.help.others.count:
    let id = PlayerId(number)
    days.live(id, if id == start.player: start.step else: DayStep.low)
  days.swapAbilities

proc passDay*(days: PlayerDays) =
  ## The whole day.
  let today = days.people.market.today
  if (today.month, today.day) == europeanSpring: days.letIn
  days.goOn(DayPlace())
