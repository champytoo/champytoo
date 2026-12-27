## The page where one of the people who play is chosen.

import std/options
import ../sim/games
import bars, main_menu, names, page

const
  rows = 15
  columns = 3
  listArea = area(20, 90, 601, 331)
  listMargin = 2

func managerChoicePage*(lettering: Lettering; game: Game): Page =
  ## A list of everybody who plays. The target of each has the number of the person.
  result = newPage(lettering, managersPhoto)
  result.addTitle("Select Manager")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addDone
  result.addShade(listArea)
  let inner = listArea.inside(listMargin)
  let (across, down) = (inner.across.split(columns), inner.down.split(rows + 1))
  for id, human in game.humans:
    let line = down[int(id) mod rows]
    let place = area(across[int(id) div rows],
                     Stretch(start: line.start + down[0].size div 2, size: line.size))
    result.addTarget(int(id), place)
    result.writeLeft(place, game.managers[human.manager].fullName, style(large, softYellow))
