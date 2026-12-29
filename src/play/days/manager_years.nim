## The end of a season for the managers of a world: who becomes known, who retires, and who comes
## for him.

import std/options
import ../../sim/managers/[boards, manager_years, successors]
import ../../sim/start/first_day
import ../../ui/[board_comments, languages]
import ../../world/bookkeeping
import year_end

proc leave(ending: YearEnd; id: ManagerId; club: ClubId) =
  ## Tell everybody that the manager of a club retires, and leave it without one. The database has
  ## two managers for some clubs. Only one of them has the job, and it stays his when the other one
  ## retires.
  let present = ending.game.clubs[club].manager
  if present.isNone or present != some(id) and
      mistakenRetirement notin ending.people.kept: return
  ending.tell(ending.game.tellRetirement(club))
  ending.game.dismiss(club)
  ending.people.market.lookAgain

proc letTakeOver(ending: YearEnd; id: ManagerId; player: PlayerId) =
  ## Let a player become a manager, who is called as before.
  template manager: untyped = ending.game.managers[id]
  template known: untyped = ending.game.players[player]
  var career = ending.world.playerAnnals[player].career
  career.noteSeason(ending.game, known)
  (manager.firstName, manager.secondName) = (known.firstName, known.secondName)
  let skilled = if strangersSkills in ending.people.kept: Player() else: known
  ending.game.takeOver(id, player, career, skilled, ending.random)

proc letSomebodyCome(ending: YearEnd; id: ManagerId) =
  ## Put somebody new in the place of a manager, of whom nothing is known.
  template manager: untyped = ending.game.managers[id]
  let nation = manager.nation.get
  (manager.firstName, manager.secondName) = ending.drawName(nation)
  ending.game.begin(id, ending.random)
  ending.world.managerNotes[id].setLen(0)
  manager.monthPoints = 0
  let former = ending.game.findFormerPlayer(nation, ending.game.players.len, ending.random)
  if former.isSome: ending.letTakeOver(id, former.get)

proc endForManagers*(ending: YearEnd) =
  ## Go through all managers.
  ending.showWork(tr"Updating Managers")
  for id in ending.game.managers.ids:
    template manager: untyped = ending.game.managers[id]
    manager.updateReputation(ending.game.isUnseen(manager) and
                             forgottenManagers notin ending.people.kept)
    if manager.decidesToRetire(ending.game.seasonsBegun, ending.random):
      if manager.club.isSome: ending.leave(id, manager.club.get)
      ending.letSomebodyCome(id)
      ending.game.completeManager(id, ending.random)
    inc manager.yearsInGame
