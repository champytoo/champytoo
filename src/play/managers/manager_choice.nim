## Let one of the people who play say who they are.

import std/options
import ../../sim/games
import ../../ui/[bars, display, manager_choice]

proc chooseManager*(display: Display; game: Game): Option[ManagerId] =
  ## The manager as whom they play. A single one is not asked.
  if game.humans.len == 0: return none(ManagerId)
  if game.humans.len == 1: return some(game.humans[HumanId(0)].manager)
  display.show(managerChoicePage(display.lettering, game))
  let number = display.ask
  if number == doneTarget: none(ManagerId) else: some(game.humans[HumanId(number)].manager)
