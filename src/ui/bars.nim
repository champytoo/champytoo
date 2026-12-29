## Rows of buttons, such as those at the bottom of most pages.

import std/options
import ../sim/lists
import languages, page

type
  BarButton* = object
    number*: Option[int] ## of its target, if it can be pressed
    texts*: seq[string]
    size*: TextSize
    color*: PaletteColor
    background*: PaletteColor
    club*: Option[ClubId] ## whose page it opens

  Tab* = tuple[number: int, texts: seq[string]]

const
  bottomBar* = area(10, 445, 621, 31)
  factfileArea* = area(0, 57, 101, 21) ## below the title
  bottomWeights = [1, 3, 1]
  doneTarget* = 99
  escapeTarget* = 100 ## of no button: the player goes back from a page whose `Done` leads on

func barButton*(number: Option[int]; texts: seq[string]; size: TextSize; color = white;
                background = gray; club = none(ClubId)): BarButton =
  BarButton(number: number, texts: texts, size: size, color: color, background: background,
            club: club)

func addButton*(page: var Page; area: Area; button: BarButton) =
  page.addButton(area, button.texts, button.number, style(button.size, button.color),
                 box(button.background), button.club)

func addBar*(page: var Page; area: Area; buttons: openArray[BarButton];
             weights: openArray[int] = []) =
  ## Buttons next to each other, as wide as their weights, or all the same.
  let columns = if weights.len > 0: area.columns(weights) else: area.columns(buttons.len)
  for i, column in columns: page.addButton(column, buttons[i])

func addFactfile*(page: var Page; number: int; player: PlayerId; area = factfileArea) =
  ## The button that leads to the page of a player and back.
  page.addButton(area, [tr"Factfile"], some(number), style(tiny, white), box(gray),
                 player = some(player))

func addSquad*(page: var Page; number: int; club: ClubId) =
  ## The button that leads to the players of a team and back.
  page.addButton(factfileArea, [tr"Squad"], some(number), style(tiny, white), box(gray),
                 club = some(club))

func addTabs*(page: var Page; area: Area; tabs: openArray[Tab]; shown: int) =
  ## Buttons to choose what the page shows, with the present choice pressed.
  var buttons: seq[BarButton]
  for tab in tabs:
    let isShown = tab.number == shown
    buttons.add barButton(some(tab.number), tab.texts, tiny,
                          color = if isShown: softYellow else: silver,
                          background = if isShown: darkGray else: gray)
  page.addBar(area, buttons)

func namedDone(name: string): BarButton = barButton(some(doneTarget), @[name], large)

template cancelButton*: BarButton = namedDone(tr"Cancel")

template doneButton*: BarButton = namedDone(tr"Done")

func addDone*(page: var Page) =
  ## The button to leave a page.
  page.addBar(bottomBar, [doneButton])

func addBottom*(page: var Page; previous, next: int) =
  ## The same between two buttons to turn the pages, which have these numbers.
  page.addBar(bottomBar, [barButton(some(previous), @(tr"Previous Screen".splitRows), tiny),
                          doneButton, barButton(some(next), @(tr"Next Screen".splitRows), tiny)],
              bottomWeights)
  page.letTurn(previous, next)
