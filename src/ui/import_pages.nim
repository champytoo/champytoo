## The pages to find a game that the original has saved: where to look, and what is in a folder.

import std/options
import ../sim/games
import bars, list_pages, menu, page, start_menu

type FolderRow* = object
  ## Something that can be chosen in a folder.
  name*, note*: string
  isGame*: bool

const
  firstRowTarget* = 2
  weights = [3, 1]
  whichFolder = "Look for the folder of Championship Manager 97/98 where you saved your game."
  whichGame = "Choose the game to go on with."
  (pathRight, pathTop, pathRoom) = (635, 57, 480)

func placesPage*(lettering: Lettering; places: seq[string]): Page =
  ## Where to look first. The target of each place is where it is in the list.
  var menu = Menu(photo: anyPhoto, title: $importItem, subtitle: "Where Is Your Game ?")
  for number, place in places: menu.items.add MenuItem(text: place, number: number)
  result = menuPage(lettering, Game(), menu, bottom = cancelButton)
  result.back = some(doneTarget)

func addPath(page: var Page; path: string) =
  ## Which folder this is. Of a long path the end says more.
  var shown = path
  var start = 0
  while page.lettering.width(shown, tiny) > pathRoom:
    inc start
    while start < path.high and path[start] in '\x80' .. '\xBF': inc start # within a letter
    shown = "..." & path[start .. ^1]
  page.addNote(pathRight, pathTop, shown, toLeft = true)

func folderPage*(lettering: Lettering; path: string; rows: seq[FolderRow]; pages: Pages): Page =
  ## What is in a folder. The targets of the rows that are shown are counted from `firstRowTarget`.
  var hasGame = false
  for row in rows: hasGame = hasGame or row.isGame
  result = listPage(lettering, Game(), $importItem, titleColors,
                    if hasGame: "Choose a Game" else: "Choose a Folder", pages)
  result.addPath(path)
  result.opening.screen = path
  result.writeCentered(headerCells([1], 2 * rowsPerPage + 2)[0],
                       [if hasGame: whichGame else: whichFolder], style(small, white))
  let shown = pages.rowsShown(rows.len)
  for i in shown:
    let cells = weights.cells(i - shown.a)
    let whole = area(cells[0].x, cells[0].y, listArea.x + listArea.width - cells[0].x,
                     cells[0].height)
    result.addTarget(firstRowTarget + i - shown.a, whole)
    let color = if rows[i].isGame: softYellow else: silver
    result.writeLeft(cells[0], " " & rows[i].name, style(large, color))
    result.writeCentered(cells[1], [rows[i].note], style(small, color))
