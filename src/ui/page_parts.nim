## What pages are put together from: headings, rows of buttons, menus, amounts to choose, and longer
## texts.

import std/[math, options, sequtils, strutils]
import ../sim/[games, lists]
import languages, page
from pictures import pictureWidth

# --- Layout ---
# Where the same things are on many pages.

const
  topBar* = area(10, 65, 621, 31) ## for tabs or buttons, on a page without a subtitle
  lowerBar* = area(10, 414, 621, 31) ## for more of them, right above `bottomBar`
  bottomBar* = area(10, 445, 621, 31)
  mainArea* = area(20, 120, 601, 301) ## dim, with a list or a text, below a subtitle
  tallArea* = area(20, 80, 601, 341) ## the same if there is none
  listMargin* = 2 ## between the edge of such an area and the rows of a list in it
  smallButtonHeight = 21
  (textMargin, textWidth, textRowHeight) = (10, 580, 23)

func cornerArea*(width: int; isOnRight = false): Area =
  ## Room for small buttons right below the title, at the left or the right edge of the page.
  area(if isOnRight: pictureWidth - width else: 0, belowTitle, width, smallButtonHeight)

func textRow*(area: Area): Area =
  ## The first row of a longer text in such an area, for `addParagraphs`.
  area(area.x + textMargin, area.y + textMargin, textWidth, textRowHeight)

# --- Headings ---
# What stands above most pages.

func addToday*(page: var Page; game: Game) =
  ## Today's date. Before a game has begun there is none.
  if game.today.isSome: page.addDate(game.weekday, game.today.get)

func clubPage*(lettering: Lettering; game: Game; club: ClubId; subtitle: string;
               photo = Photo()): Page =
  ## A page below the name of a team, in its colors, with nothing on it yet.
  result = newPage(lettering, photo)
  result.addTitle(game.clubs[club].englishLongName, game.clubs[club].homeColors)
  result.addSubtitle(subtitle)
  result.addToday(game)

# --- Bars ---
# Rows of buttons, such as those at the bottom of most pages.

type
  BarButton* = object
    number*: Option[int] ## of its target, if it can be pressed
    texts*: seq[string]
    size*: TextSize
    color*: PaletteColor
    background*: PaletteColor
    club*: Option[ClubId] ## whose page it opens
    isStart*: bool ## Whoever plays without a mouse begins there.

  Tab* = tuple[number: int; texts: seq[string]]
  Sections* = object
    ## The parts of a page that are pages of their own kinds, with a tab for each.
    tabs*: seq[Tab]
    shown*: int ## the number of its tab

const
  sectionsBar = area(20, 60, 601, 31)
  cornerButtonArea* = cornerArea(101)
  bottomWeights = [1, 3, 1]
  doneTarget* = 99
  escapeTarget* = 100 ## The player goes back from a page whose `Done` leads on, or that has none.

func barButton*(number: Option[int]; texts: seq[string]; size: TextSize; color = white;
                background = gray; club = none(ClubId)): BarButton =
  BarButton(number: number, texts: texts, size: size, color: color, background: background,
            club: club)

func addButton*(page: var Page; area: Area; button: BarButton) =
  page.addButton(area, button.texts, button.number, style(button.size, button.color),
                 box(button.background), button.club)
  if button.isStart: page.opening.start = button.number

func addBar*(page: var Page; area: Area; buttons: openArray[BarButton];
             weights: openArray[int] = []) =
  ## Buttons next to each other, as wide as their weights, or all the same.
  let columns = if weights.len > 0: area.columns(weights) else: area.columns(buttons.len)
  for i, column in columns: page.addButton(column, buttons[i])

func addFactfile*(page: var Page; number: int; player: PlayerId; area = cornerButtonArea) =
  ## The button that leads to the page of a player and back.
  page.addButton(area, [tr"Factfile"], some(number), style(tiny, white), box(gray),
                 player = some(player))

func addSquad*(page: var Page; number: int; club: ClubId) =
  ## The button that leads to the players of a team and back.
  page.addButton(cornerButtonArea, [tr"Squad"], some(number), style(tiny, white), box(gray),
                 club = some(club))

func tabButton*(number: int; texts: seq[string]; isShown: bool; size = tiny): BarButton =
  ## A button to choose what the page shows. It looks pressed if that is what the page shows now.
  barButton(some(number), texts, size, color = if isShown: softYellow else: silver,
            background = if isShown: darkGray else: gray)

func addTabs*(page: var Page; area: Area; tabs: openArray[Tab]; shown: int) =
  ## Several of these.
  var buttons: seq[BarButton]
  for tab in tabs: buttons.add tabButton(tab.number, tab.texts, isShown = tab.number == shown)
  page.addBar(area, buttons)

func tabBeside*(tabs: openArray[int]; shown, step: int): Option[int] =
  ## The one before or after the one that is shown. After the last comes the first again.
  if tabs.len < 2: none(int) else: some(tabs[euclMod(tabs.find(shown) + step, tabs.len)])

func letTurnTabs*(page: var Page; tabs: openArray[int]; shown: int;
                  previousPage = none(int); nextPage = none(int)) =
  ## Let a controller go through the tabs with these numbers as if they were pages. If the tab that
  ## is shown has pages itself, these buttons lead to those around the one of now, which come first.
  page.opening.turns = [if previousPage.isSome: previousPage else: tabs.tabBeside(shown, -1),
                        if nextPage.isSome: nextPage else: tabs.tabBeside(shown, 1)]

func addSections*(page: var Page; sections: Sections) =
  ## The tabs of these below the title. A controller goes through them too, but not through the tabs
  ## or pages that a section has itself: the same buttons for both would confuse players.
  page.addTabs(sectionsBar, sections.tabs, sections.shown)
  page.letTurnTabs(sections.tabs.mapIt(it.number), sections.shown)

func has*(sections: Sections; number: int): bool = sections.tabs.anyIt(it.number == number)
  ## Is it the number of one of their tabs?

func namedDone(name: string; isStart: bool): BarButton =
  result = barButton(some(doneTarget), @[name], large)
  result.isStart = isStart

template cancelButton*: BarButton = namedDone(tr"Cancel", isStart = false)

template doneButton*: BarButton = namedDone(tr"Done", isStart = true)

func addDone*(page: var Page) =
  ## The button to leave a page.
  page.addBar(bottomBar, [doneButton])

func goBackButton*(number: int): BarButton = barButton(some(number), @[tr"Cancel"], large)
  ## The one to go back where no `Done` does that.

func addDoneAndCancel*(page: var Page; cancel: int; done = doneButton) =
  ## The buttons to go on and to go back. The second one has the number `cancel`.
  page.addBar(bottomBar, [done, goBackButton(cancel)], [3, 1])
  page.back = some(cancel)

func previousButton*(number: int): BarButton =
  barButton(some(number), @(tr"Previous Screen".splitRows), tiny)

func nextButton*(number: int): BarButton =
  barButton(some(number), @(tr"Next Screen".splitRows), tiny)

func addBottom*(page: var Page; previous, next: int; leave = doneButton) =
  ## The same between two buttons to turn the pages, which have these numbers.
  page.addBar(bottomBar, [previousButton(previous), leave, nextButton(next)], bottomWeights)
  page.letTurn(previous, next)

# --- Menu ---
# A page with a few large buttons to go on from.

type
  MenuItem* = object
    text*: string
    notes*: seq[string] ## in rows of their own below the text
    number*: int ## of its target
  Menu* = object
    photo*: Photo
    title*: string
    colors* = titleColors
    subtitle*: string ## or `Please Select`, if there is none
    items*: seq[MenuItem]

const
  buttonGap = 4
  menuMiddle = 270 ## of the rows, from the top
  buttonWidth = 130
  tallButton = 110
  lowButton = 80 ## when there are three rows
  lowestButton = 70 ## when there are four

  # How many buttons each row has, by how many there are.
  buttonsInRows = [@[1], @[2], @[2, 1], @[2, 2], @[3, 2], @[3, 3], @[4, 3], @[4, 4], @[3, 3, 3],
                   @[3, 4, 3], @[4, 4, 3], @[4, 4, 4], @[3, 4, 3, 3]]

func span(size, count: int): int =
  ## How much room buttons in a row take, with the gaps between them.
  count * (size + buttonGap) - buttonGap

func addLargeButtons*(page: var Page; items: seq[MenuItem]) =
  ## The buttons in the middle of the page.
  let counts = buttonsInRows[items.len - 1]
  let height = case counts.len
    of 1, 2: tallButton
    of 3: lowButton
    else: lowestButton
  let top = menuMiddle - span(height, counts.len) div 2
  var shown = 0
  for row, count in counts:
    let left = (pictureWidth - span(buttonWidth, count)) div 2
    for column in 0 ..< count:
      let item = items[shown]
      page.addButton(area(left + column * (buttonWidth + buttonGap),
                          top + row * (height + buttonGap), buttonWidth, height),
                     item.text.inRows & item.notes, some(item.number), style(large, silver), glass)
      inc shown

func menuPage*(lettering: Lettering; game: Game; menu: Menu; bottom = doneButton;
               turners = none(tuple[previous, next: int])): Page =
  ## The whole page, with one wide button at the bottom, or between those that turn the pages if the
  ## menu has some. Whoever plays without a mouse begins at the first item and not at `Done`, as one
  ## opens a menu to go further.
  result = newPage(lettering, menu.photo)
  result.addTitle(menu.title, menu.colors)
  result.addSubtitle(if menu.subtitle == "": tr"Please Select" else: menu.subtitle)
  result.addToday(game)
  result.addLargeButtons(menu.items)
  if turners.isNone: result.addBar(bottomBar, [bottom])
  else: result.addBottom(turners.get.previous, turners.get.next, leave = bottom)
  if menu.items.len > 0: result.opening.start = some(menu.items[0].number)

# --- Stepper ---
# A row for choosing an amount: what it is, and buttons for less, for more, and to begin again.

type
  StepperChange* = enum
    ## The buttons, whose numbers follow each other.
    less, more, startAgain
  Stepper* = object
    label*: Text
    first*: int ## the number of the first button
    keptPart*: int ## the number under which the background of the amount is remembered
    room*: int ## the weight of the amount's width

const
  rowStyle = style(large, silver)

func columns(row: Area; stepper: Stepper): seq[Area] =
  ## The label, `-`, the amount, `+`, `=`, and room that is left over.
  row.columns([9, 1, stepper.room, 1, 1, 11])

func write(page: var Page; area: Area; amount: string) =
  page.writeLeft(area, "  " & amount, rowStyle)

func addStepper*(page: var Page; row, labelArea: Area; stepper: Stepper; amount: string) =
  ## The whole row.
  page.writeLeft(labelArea, " " & stepper.label.tr, rowStyle)
  let columns = row.columns(stepper)
  func addStep(page: var Page; column: int; text: string; change: StepperChange) =
    page.addButton(columns[column], [text], some(stepper.first + ord(change)),
                   style(medium, softYellow), box(darkBlue), repeats = change != startAgain)
  page.addStep(1, "-", less)
  page.keep(columns[2], stepper.keptPart)
  page.write(columns[2], amount)
  page.addStep(3, "+", more)
  page.addStep(4, "=", startAgain)
  page.letStep(stepper.first + ord(less), stepper.first + ord(more))

func showAmount*(page: var Page; row: Area; stepper: Stepper; amount: string) =
  ## Write another amount where the old one is.
  let area = row.columns(stepper)[2]
  page.putBack(area, stepper.keptPart)
  page.write(area, amount)

func findChange*(stepper: Stepper; number: int): Option[StepperChange] =
  ## What a button with this number does, if it belongs to the row.
  StepperChange.numbered(number - stepper.first)

# --- Paragraphs ---
# Longer texts, in rows as wide as an area.

type TextRow = object
  words: seq[string]
  isStretched: bool ## to the whole width, as all rows but the last one of a paragraph

const paragraphMark = '>' ## before a word that begins a new one

func splitWords(text: string): seq[string] =
  ## The words. A question mark stays in the row of the word before it.
  result = @[]
  for word in text.split(' '):
    if result.len > 0 and word.startsWith('?'): result[^1].add " " & word
    else: result.add word

func splitParagraphs(text: string): seq[seq[string]] =
  result.add @[]
  for word in text.splitWords:
    if word.startsWith(paragraphMark): result.add @[word[1 .. ^1]]
    else: result[^1].add word

func breakRows(lettering: Lettering; words: seq[string]; size: TextSize; width: int): seq[TextRow] =
  ## Share words among rows, as many as fit in each.
  let space = lettering.width(" ", size)
  var used = 0
  result = @[]
  for word in words:
    let needed = lettering.width(word, size)
    if result.len > 0 and used + space + needed <= width:
      result[^1].words.add word
      used += space + needed
    else:
      if result.len > 0: result[^1].isStretched = true
      result.add TextRow(words: @[word])
      used = needed

func addRow(page: var Page; x, y, width: int; row: TextRow; style: Style) =
  let lettering = page.lettering
  let used = lettering.width(row.words.join(" "), style.size)
  var space = lettering.width(" ", style.size)
  if row.isStretched and row.words.len > 1: space += (width - used) div (row.words.len - 1)
  var left = x
  for word in row.words:
    page.writeAt(left, y, word, style)
    left += lettering.width(word, style.size) + space

func breakRows(lettering: Lettering; text: string; size: TextSize; width: int): seq[TextRow] =
  ## All rows of a text.
  result = @[]
  for paragraph in text.splitParagraphs: result.add lettering.breakRows(paragraph, size, width)

func countRows*(lettering: Lettering; text: string; size: TextSize; width: int): int =
  ## How many rows a text needs.
  lettering.breakRows(text, size, width).len

func addParagraphs*(page: var Page; area: Area; text: string; style: Style;
                    mostRows = int.high): int {.discardable.} =
  ## Write a text whose paragraphs begin with `>`. The height of the area is that of one row.
  ## Returns how many rows there are. A translation that needs too many gets smaller letters.
  var style = style
  var rows = page.lettering.breakRows(text, style.size, area.width)
  while isTranslated() and rows.len > mostRows and style.size > low(TextSize):
    dec style.size
    rows = page.lettering.breakRows(text, style.size, area.width)
  for i, row in rows: page.addRow(area.x, area.y + i * area.height, area.width, row, style)
  rows.len

# --- Hints ---
# A box that explains what the pointer is on.

const
  hintArea = tallArea.columns([1, 5, 1])[1].rows(5)[2] ## in the middle of the page
  hintMargin = 10
  behindHint = 0 ## what the hint covers is remembered under this number
  hintRowHeight = 15
  mostHintRows = 3 ## below the title

func hintPage*(lettering: Lettering; title, text: string; isFirst: bool): Page =
  ## Show a hint. What the first one covers comes back at the end.
  result = newPage(lettering)
  if isFirst: result.keep(hintArea, behindHint)
  result.addBox(hintArea, box(gray))
  let inner = hintArea.inside(hintMargin)
  result.writeAt(inner.x, inner.y, title, style(small, softYellow))
  result.addParagraphs(area(inner.x, inner.y + hintRowHeight, inner.width, hintRowHeight), text,
                       style(small, white), mostHintRows)

func endOfHint*(lettering: Lettering): Page =
  ## As in the original, the black line at the right edge of the box stays.
  result = newPage(lettering)
  result.putBack(hintArea, behindHint)

# --- Dialog ---
# The large dim area in the middle of a page on which people agree about something: a text, and
# below it rows, for example of amounts to choose.

type Dialog* = object
  area*: Area
  rowCount*: int

func row*(dialog: Dialog; number: int): Area =
  ## One of its rows. The first ones are below the text.
  dialog.area.inside(listMargin).rows(dialog.rowCount)[number]

func addDialog*(page: var Page; dialog: Dialog; text: string; style = rowStyle;
                mostRows = int.high): int =
  ## Dim the area and write the text. Returns the number of the first free row.
  page.addShade(dialog.area)
  page.addParagraphs(dialog.area.textRow, text, style, mostRows)
