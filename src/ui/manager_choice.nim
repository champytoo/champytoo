## The page where one of the people who play is chosen.

import std/[options, sequtils]
import ../sim/games
import bars, languages, list_pages, main_menu, names, page

const
  (previousPeople*, nextPeople*) = (97, 98)
  rows = 15
  columns = 3
  listArea = area(20, 90, 601, 331)
  listMargin = 2
  peoplePerPage* = rows * columns

func managerChoicePage*(lettering: Lettering; game: Game; pages: Pages): Page =
  ## A list of everybody who plays. The first target of a page is that of the first person there.
  result = newPage(lettering, managersPhoto)
  result.addTitle(tr"Select Manager")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if pages.count > 1:
    result.addPageCount(pages.shown, pages.count)
    result.addBottom(previousPeople, nextPeople)
  else: result.addDone
  result.addShade(listArea)
  let inner = listArea.inside(listMargin)
  let (across, down) = (inner.across.split(columns), inner.down.split(rows + 1))
  for i, number in toSeq(pages.rowsShown(game.humans.len, peoplePerPage)):
    let line = down[i mod rows]
    let place = area(across[i div rows],
                     Stretch(start: line.start + down[0].size div 2, size: line.size))
    let manager = game.managers[game.humans[HumanId(number)].manager]
    result.addTarget(i, place)
    result.writeLeft(place, manager.fullName, style(large, softYellow))
