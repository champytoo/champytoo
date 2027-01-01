## Pages with a list, of which the player sees a dozen rows at a time.

import std/options
import ../sim/[games, lists]
import display, page, page_parts

type Pages* = object
  ## Which one of the pages of a list this is.
  shown*, count*: int

const
  rowsPerPage* = 12
  listArea* = mainArea
  (previousTarget*, nextTarget*) = (0, 1)
  cornerTarget* = 98 ## the button below the title: to add something, for example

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

func cells*(weights: openArray[int]; line: int; lines = rowsPerPage + 1;
            place = listArea): seq[Area] =
  ## The cells of a row of the list, which begins half a row below the upper edge.
  place.inside(listMargin).shiftedRows(lines - 1)[line].columns(weights)

func headerCells*(weights: openArray[int]; lines: int; line = 0; place = listArea): seq[Area] =
  ## The cells of a row at the upper edge, or of one so many lines below it.
  place.inside(listMargin).rows(lines)[line].columns(weights)

func listPage*(lettering: Lettering; game: Game; title: string; colors: Colors; subtitle: string;
               pages: Pages; isCounted = true; leave = doneButton; place = listArea;
               lowered = 0): Page =
  ## The page with no rows yet. The subtitle can be `lowered`.
  result = newPage(lettering)
  result.addTitle(title, colors)
  result.addSubtitle(subtitle, lowered)
  result.addToday(game)
  if isCounted: result.addPageCount(pages.shown, pages.count)
  result.addShade(place)
  result.addBottom(previousTarget, nextTarget, leave)

func listPage*(lettering: Lettering; game: Game; competition: CompetitionId; subtitle: string;
               pages: Pages; isCounted = true): Page =
  ## The same below the name of a competition.
  listPage(lettering, game, game.competitions[competition].name,
           game.competitions[competition].colors, subtitle, pages, isCounted)

func addPageButtons*(page: var Page; pages: Pages; previous = previousTarget;
                     next = nextTarget) =
  ## The button to leave, and if there are several pages also those to turn them.
  if pages.count > 1:
    page.addPageCount(pages.shown, pages.count)
    page.addBottom(previous, next)
  else: page.addDone

func addCorner*(page: var Page; text: string) =
  if text != "":
    page.addButton(cornerButtonArea, [text], some(cornerTarget), style(tiny, white), box(gray))

func addNumber*(page: var Page; area: Area; text: string) =
  ## The number of a row, in a small dark box.
  page.addTextBox(area, text, style(small, cyan), box(darkBlue))

func addValue*(page: var Page; area: Area; text: string) =
  ## What a row is sorted by.
  page.addTextBox(area, text, style(small, black), box(gray))

# --- Turning pages ---

proc turn*(pages: var Pages; display: Display; number: int; previous = previousTarget;
           next = nextTarget): bool =
  ## Go to another page of a list, if this is one of the two buttons for that.
  result = number in [previous, next]
  if result:
    pages.shown = display.turnPage(pages.shown, pages.count, if number == next: 1 else: -1)

proc askForButton*(display: Display; tab: int; pages: Pages; previous, next: int): int =
  ## Wait for a button that leads to something else than what is shown, which is a page of a tab.
  while true:
    result = display.ask(ignored = some(tab))
    let isPastEnd = result == previous and pages.shown == 1 or
      result == next and pages.shown == pages.count
    if not isPastEnd: return

proc browse*(display: Display; count: int; makePage: proc (pages: Pages): Page {.gcsafe.};
             first = 1) =
  ## Show the pages until the player leaves them. Each is made anew when it is shown.
  var pages = Pages(shown: first, count: count)
  while true:
    display.show(makePage(pages))
    while true: # until a button leads somewhere
      let (number, shown) = (display.ask, pages.shown)
      if number == doneTarget: return
      if not pages.turn(display, number): break # the page of a club or a player was open
      if pages.shown != shown: break
