## The end of a season for the managers: who becomes known, who retires, and who comes for him.

import std/options
import ../sim/[careers, first_day, manager_years, successors]
import season_end
export careers, season_end

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to do this")

method remember*(ending: SeasonEnd; next: ManagerId) {.base, gcsafe.} =
  ## A game that is saved from now on goes on with this manager.
  fail()

method partWithManager*(ending: SeasonEnd; club: ClubId) {.base, gcsafe.} =
  ## Tell everybody that the manager of a club retires, and leave it without one.
  fail()

method giveName*(ending: SeasonEnd; manager: ManagerId) {.base, gcsafe.} =
  ## Give somebody new a name of the country of the manager before him.
  fail()

method takeName*(ending: SeasonEnd; manager: ManagerId; player: PlayerId) {.base, gcsafe.} =
  ## Let a manager be called like the player who he was.
  fail()

method clearPast*(ending: SeasonEnd; manager: ManagerId) {.base, gcsafe.} =
  ## Nothing is known of somebody new.
  fail()

method readCareer*(ending: SeasonEnd; player: PlayerId): Career {.base, gcsafe.} =
  ## With the season that ends.
  fail()

method findSkills*(ending: SeasonEnd; player: PlayerId): Player {.base, gcsafe.} =
  ## Whose skills a player has who becomes a manager.
  fail()

proc letTakeOver(ending: SeasonEnd; id: ManagerId; player: PlayerId) =
  ## Let a player become a manager.
  let career = ending.readCareer(player)
  ending.takeName(id, player)
  ending.game.takeOver(id, player, career, ending.findSkills(player), ending.people.random)
  ending.store(player)

proc letSomebodyCome*(ending: SeasonEnd; id: ManagerId) =
  ## Put somebody new in the place of a manager.
  template manager: untyped = ending.game.managers[id]
  let (nation, player) = (manager.nation.get, manager.player)
  ending.giveName(id)
  ending.game.begin(id, ending.people.random)
  if player.isSome: ending.store(player.get)
  ending.clearPast(id)
  manager.monthPoints = 0
  let former = ending.game.findFormerPlayer(nation, ending.game.players.len, ending.people.random)
  if former.isSome: ending.letTakeOver(id, former.get)
  ending.store(id)

proc retire(ending: SeasonEnd; id: ManagerId) =
  let club = ending.game.managers[id].club
  if club.isSome: ending.partWithManager(club.get)
  ending.letSomebodyCome(id)
  ending.game.completeManager(id, ending.people.random)

proc endSeason(ending: SeasonEnd; id: ManagerId) =
  ## All that the end of a season does to a manager.
  template manager: untyped = ending.game.managers[id]
  manager.updateReputation
  if manager.decidesToRetire(ending.game.seasonsBegun, ending.people.random):
    ending.store(id)
    ending.retire(id)
  inc manager.yearsInGame
  ending.store(id)
  ending.storeRandom

proc endForManagers*(ending: SeasonEnd; first = ManagerId(0)) =
  ## Go through all managers, from one of them on.
  let count = ending.game.managers.len
  for number in int(first) ..< count:
    ending.remember(ManagerId(number))
    ending.endSeason(ManagerId(number))
    ending.showProgress(number, count)
