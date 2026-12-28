## Let one of the people who play say who they are.

import std/options
import ../../sim/games
import ../../ui/[bars, display, list_pages, manager_choice]

proc chooseManager*(display: Display; game: Game): Option[ManagerId] =
  ## The manager as whom they play. A single one is not asked.
  if game.humans.len == 0: return none(ManagerId)
  if game.humans.len == 1: return some(game.humans[HumanId(0)].manager)
  result = none(ManagerId)
  var pages = Pages(shown: 1, count: countPages(game.humans.len, peoplePerPage))
  while true:
    display.show(managerChoicePage(display.lettering, game, pages))
    let number = display.ask
    case number
    of doneTarget: return
    of previousPeople: pages.shown = max(pages.shown - 1, 1)
    of nextPeople: pages.shown = min(pages.shown + 1, pages.count)
    else:
      let person = HumanId((pages.shown - 1) * peoplePerPage + number)
      return some(game.humans[person].manager)
