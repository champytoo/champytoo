## The best managers of all games on this computer.

import std/options
import ../sim/games
import ../sim/managers/manager_tables
import bars, languages, notices, page, wording

const
  rows = 15
  listArea = area(20, 120, 601, 301)
  listMargin = 2
  weights = [3, 10, 7, 4] ## of the columns in each half

func hallOfFamePage*(lettering: Lettering; game: Game; best: seq[BestManager]): Page =
  ## Two columns of managers, each with a club and points.
  result = newPage(lettering, anyPhoto)
  result.addTitle(gameName)
  result.addSubtitle(tr"Hall Of Fame")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addShade(listArea)
  let inner = listArea.inside(listMargin)
  let across = inner.across.split(@weights & @weights)
  let down = inner.down.split(rows + 1)
  for i, manager in best:
    let (line, half) = (down[i mod rows], i div rows * weights.len)
    let row = Stretch(start: line.start + down[0].size div 2, size: line.size)
    func column(number: int): Area = area(across[half + number], row)
    result.addButton(column(0), [ordinal(i + 1)], none(int), style(tiny, cyan), box(darkBlue))
    result.writeLeft(column(1), " " & manager.name, style(small, gold))
    result.writeLeft(column(2), " " & manager.club, style(small, lightCyan))
    result.addButton(column(3), [$manager.points], none(int), style(tiny, black), box(gray))
  result.addDone
