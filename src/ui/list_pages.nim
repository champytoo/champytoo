## Pages with a list, of which the player sees a dozen rows at a time.

import std/options
import ../sim/[games, lists]
import bars, page

type Pages* = object
  ## Which one of the pages of a list this is.
  shown*, count*: int

const
  rowsPerPage* = 12
  listArea* = area(20, 120, 601, 301)
  (previousTarget*, nextTarget*) = (0, 1)
  margin = 2

func countPages*(rows: int; perPage = rowsPerPage): int = max(1, (rows + perPage - 1) div perPage)

func rowsShown*(pages: Pages; rows: int; perPage = rowsPerPage): Slice[int] =
  ## Which rows of a list are on this page.
  let first = (pages.shown - 1) * perPage
  first .. min(first + perPage, rows) - 1

func cells*(weights: openArray[int]; line: int; lines = rowsPerPage + 1): seq[Area] =
  ## The cells of a row of the list, which begins half a row below the upper edge.
  let inner = listArea.inside(margin)
  let rows = inner.down.split(lines)
  let row = Stretch(start: rows[line].start + rows[0].size div 2, size: rows[line].size)
  result = @[]
  for part in inner.across.split(weights): result.add area(part, row)

func headerCells*(weights: openArray[int]; lines: int): seq[Area] =
  ## The cells of a row at the upper edge.
  listArea.inside(margin).rows(lines)[0].columns(weights)

func listPage*(lettering: Lettering; game: Game; title: string; colors: Colors; subtitle: string;
               pages: Pages; isCounted = true): Page =
  ## The page with no rows yet.
  result = newPage(lettering)
  result.addTitle(title, colors)
  result.addSubtitle(subtitle)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if isCounted and pages.count > 1: result.addPageCount(pages.shown, pages.count)
  result.addShade(listArea)
  result.addBottom(previousTarget, nextTarget)

func listPage*(lettering: Lettering; game: Game; competition: CompetitionId; subtitle: string;
               pages: Pages; isCounted = true): Page =
  ## The same below the name of a competition.
  listPage(lettering, game, game.competitions[competition].name,
           game.competitions[competition].colors, subtitle, pages, isCounted)

func addNumber*(page: var Page; area: Area; text: string) =
  ## The number of a row, in a small dark box.
  page.addButton(area, [text], none(int), style(small, cyan), box(darkBlue))

func addValue*(page: var Page; area: Area; text: string) =
  ## What a row is sorted by.
  page.addButton(area, [text], none(int), style(small, black), box(gray))
