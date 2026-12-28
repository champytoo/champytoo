## The pages to go through the folders of the player's computer: where to begin, and what is in a
## folder.

import std/options
import ../sim/games
import bars, list_pages, menu, page

type
  FolderRow* = object
    ## Something that can be chosen in a folder.
    name*, note*: string
    isFind*: bool ## It is what the player looks for, and not another folder.
  FolderView* = object
    title*, subtitle*: string
    advice*: string ## above the list
    path*: string
    rows*: seq[FolderRow]
    pages*: Pages

const
  firstRowTarget* = 2
  weights = [3, 1]
  (pathRight, pathTop, pathRoom) = (635, 57, 480)

func placesPage*(lettering: Lettering; title, question: string; places: seq[string]): Page =
  ## Where to look first. The target of each place is where it is in the list.
  var menu = Menu(photo: anyPhoto, title: title, subtitle: question)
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

func folderPage*(lettering: Lettering; view: FolderView): Page =
  ## What is in a folder. The targets of the rows that are shown are counted from `firstRowTarget`.
  result = listPage(lettering, Game(), view.title, titleColors, view.subtitle, view.pages)
  result.addPath(view.path)
  result.opening.screen = view.path
  result.writeCentered(headerCells([1], 2 * rowsPerPage + 2)[0], [view.advice],
                       style(small, white))
  let shown = view.pages.rowsShown(view.rows.len)
  for i in shown:
    let row = view.rows[i]
    let cells = weights.cells(i - shown.a)
    let whole = area(cells[0].x, cells[0].y, listArea.x + listArea.width - cells[0].x,
                     cells[0].height)
    result.addTarget(firstRowTarget + i - shown.a, whole)
    let color = if row.isFind: softYellow else: silver
    result.writeLeft(cells[0], " " & row.name, style(large, color))
    result.writeCentered(cells[1], [row.note], style(small, color))
