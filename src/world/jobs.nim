## How a manager comes to a team and leaves it, and what is written down about that.

import std/sequtils
import ../sim/[bugs, teams]
import ../sim/managers/[boards, manager_years]
import ../sim/transfers/[market, moves]
import bookkeeping, record_books, worlds

func dismiss*(world: World; team: ClubId; kept: set[Bug] = {}) =
  ## Take the job from the manager of a team. In the original the players whom a person has listed
  ## stay for sale until somebody else has the job.
  let manager = world.game.clubs[team].manager
  if manager.isSome and world.game.managers[manager.get].human.isSome and leaversLists notin kept:
    world.game.takeOffLists(team)
  world.game.dismiss(team)

func expectPlace(world: World; team: ClubId) =
  ## Let the board of a club say what place it expects of a new manager.
  let division = world.game.clubs[team].division
  if division.isNone: return
  let place = world.campaigns[division.get].findPlace(team)
  if place.isNone: return
  let table = world.campaigns[division.get].tables[place.get.group]
  template expected: untyped = world.clubAnnals[team].expectedPlaces[int(division.get)]
  expected = table.expectPlace(team, expected)

func forgetAnswers(world: World; team: ClubId) =
  ## The job is taken: it does not matter any more who wanted it.
  for desk in world.desks.items.mitems:
    desk.applications.keepItIf(it != team)
    desk.refusals.keepItIf(it != team)

func engage*(world: World; team: ClubId; id: ManagerId; kept: set[Bug] = {}) =
  ## Give a manager the job at a team that has none.
  world.game.engage(team, id, kept)
  if not world.game.isNational(team): world.expectPlace(team)
  world.forgetAnswers(team)

func noteStart*(world: World; team: ClubId) =
  ## A manager has begun at a team.
  let division = if world.game.isNational(team): none(CompetitionId)
                 else: world.game.clubs[team].division
  world.noteInCareer(world.game, team, CareerNote(event: tookOver, competition: division))

func noteEnd*(world: World; team: ClubId; hasResigned: bool) =
  ## A manager is about to go.
  world.noteInCareer(world.game, team, CareerNote(event: if hasResigned: resigned else: dismissed))

func addPerson(world: World; manager: Manager): ManagerId =
  ## Put a new person among the managers and among those who play.
  result = ManagerId(world.game.managers.len)
  var person = manager
  person.firstName = world.names.shareAny(manager.firstName, firstNames)
  person.secondName = world.names.shareAny(manager.secondName, familyNames)
  world.game.managers.add person
  world.game.humans.add Human(manager: result)
  world.managerNotes.add @[]
  world.desks.add Desk()

proc releasePlayer(world: World; id: PlayerId) =
  ## Let him look for another club. No rule tells anybody about that.
  let books = world.openBooks(marksExchanges = false, tell = nil)
  world.withMarket(market): market.release(id, market.game.freeTransfer.get, books)

proc letManagerGo*(world: World; team: ClubId; kept: set[Bug]) =
  ## The manager of a team loses the job. One who also plays there leaves as a player too.
  let manager = world.game.clubs[team].manager
  if manager.isNone: return
  let player = world.game.managers[manager.get].player
  world.dismiss(team, kept)
  if player.isSome: world.releasePlayer(player.get)

proc join*(world: World; team: ClubId; manager: Manager; news: News; kept: set[Bug] = {}) =
  ## Let a new person lead a team. Who leads it now has to go, also as a player.
  if not world.game.isBeingSetUp: world.noteBest(team, news)
  let id = world.addPerson(manager)
  let before = world.game.clubs[team].manager
  if before.isSome:
    let player = world.game.managers[before.get].player
    if player.isSome: world.releasePlayer(player.get)
  world.dismiss(team, kept)
  world.engage(team, id, kept)
  world.noteStart(team)

func resign*(world: World; team: ClubId; kept: set[Bug]) =
  ## The manager of a team has given up the job.
  world.noteEnd(team, hasResigned = true)
  world.dismiss(team, kept)

func retire*(world: World; manager: ManagerId) =
  ## Forget a person who stops playing. The last person gets the number, as in `manager_years.nim`.
  let free = world.game.managers[manager].human.get
  world.game.retire(manager)
  world.desks[free] = world.desks[HumanId(world.desks.len - 1)]
  world.desks.items.setLen(world.desks.len - 1)
