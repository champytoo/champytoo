## Pages with a list, of which the player sees a dozen rows at a time.

import std/options
import ../sim/[games, lists]
import page, page_parts

type Pages* = object
  ## Which one of the pages of a list this is.
  shown*, count*: int

const
  rowsPerPage* = 12
  listArea* = area(20, 120, 601, 301)
  (previousTarget*, nextTarget*) = (0, 1)
  cornerTarget* = 98 ## the button below the title: to add something, for example
  margin = 2

func countPages*(rows: int; perPage = rowsPerPage): int = max(1, (rows + perPage - 1) div perPage)

func rowsShown*(pages: Pages; rows: int; perPage = rowsPerPage): Slice[int] =
  ## Which rows of a list are on this page.
  let first = (pages.shown - 1) * perPage
  first .. min(first + perPage, rows) - 1

func letTurnTabs*(page: var Page; tabs: openArray[int]; shown: int; pages: Pages;
                  previous, next: int) =
  ## The same for a tab with pages, which these two targets turn. Beyond them come the other tabs.
  page.letTurnTabs(tabs, shown, if pages.shown > 1: some(previous) else: none(int),
                   if pages.shown < pages.count: some(next) else: none(int))

func cells*(weights: openArray[int]; line: int; lines = rowsPerPage + 1): seq[Area] =
  ## The cells of a row of the list, which begins half a row below the upper edge.
  listArea.inside(margin).shiftedRows(lines - 1)[line].columns(weights)

func headerCells*(weights: openArray[int]; lines: int; line = 0): seq[Area] =
  ## The cells of a row at the upper edge, or of one so many lines below it.
  listArea.inside(margin).rows(lines)[line].columns(weights)

func listPage*(lettering: Lettering; game: Game; title: string; colors: Colors; subtitle: string;
               pages: Pages; isCounted = true; leave = doneButton; raised = 0): Page =
  ## The page with no rows yet.
  result = newPage(lettering)
  result.addTitle(title, colors)
  result.addSubtitle(subtitle, raised)
  result.addToday(game)
  if isCounted: result.addPageCount(pages.shown, pages.count)
  result.addShade(listArea)
  result.addBottom(previousTarget, nextTarget, leave)

func listPage*(lettering: Lettering; game: Game; competition: CompetitionId; subtitle: string;
               pages: Pages; isCounted = true): Page =
  ## The same below the name of a competition.
  listPage(lettering, game, game.competitions[competition].name,
           game.competitions[competition].colors, subtitle, pages, isCounted)

func addCorner*(page: var Page; text: string) =
  if text != "":
    page.addButton(factfileArea, [text], some(cornerTarget), style(tiny, white), box(gray))

func addNumber*(page: var Page; area: Area; text: string) =
  ## The number of a row, in a small dark box.
  page.addTextBox(area, text, style(small, cyan), box(darkBlue))

func addValue*(page: var Page; area: Area; text: string) =
  ## What a row is sorted by.
  page.addTextBox(area, text, style(small, black), box(gray))
