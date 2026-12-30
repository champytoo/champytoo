## The menus that everything else is reached from, and the pages to go through folders.

import std/[options, sequtils, strutils]
import ../io/texts
import ../sim/games
import ../sim/competitions/competition_ranks
import languages, list_pages, names, notices, page, page_parts, wording

# --- Main menu ---
# The menus that everything else is reached from: the front one, and those of managers and options.

type
  MainItem* = enum
    goOnItem = "Done", competitionsItem = "Competition Info", squadsItem = "Squad Details"
    managersItem = "Manager Info", transfersItem = "Player Search & Transfers"
    boardItem = "Board & FA Confidence", optionsItem = "Save Game & Options"
  ManagersItem* = enum
    reputationsItem = "Overall Reputations", pointsItem = "Performance Points"
    jobNewsItem = "Job News", addItem = "Add More Managers", resignItem = "Resign As Manager"
    holidayItem = "Manager Holiday", retireItem = "Retire as Manager"
    hallOfFameItem = "Hall Of Fame"
  OptionsItem* = enum
    saveItem = "Save Game", creditsItem = "Credits"
    choicesItem = "Game Options" ## which the original did not have, nor what follows
    quitItem = "Quit Game"

const managersPhoto* = Photo(file: "bobby.pcx")

func listItems(Item: typedesc[enum]): seq[MenuItem] =
  ## A button for each value.
  result = @[]
  for item in Item: result.add MenuItem(text: item.trName, number: ord(item))

func describeSeason(game: Game): string =
  ## Which season of the game it is, and whether it is over.
  if game.isCloseSeason: tr("Close Season #{number}", number = game.seasonsBegun)
  else: tr("Season #{number}", number = game.seasonsBegun)

func mainMenuPage*(lettering: Lettering; game: Game): Page =
  ## The front menu, on any photo. At the bottom it has words but no button.
  let menu = Menu(photo: anyPhoto, title: describeLong(game.weekday, game.today.get),
                  subtitle: game.describeSeason, items: listItems(MainItem))
  result = menuPage(lettering, game, menu,
                    bottom = barButton(none(int), @[tr"Please Select"], large))
  result.opening.isHome = true
  result.opening.guarded = some(ord(goOnItem))

func managersMenu*(): Menu =
  Menu(photo: managersPhoto, title: tr"Manager Information", items: listItems(ManagersItem))

func optionsMenu*(hasNewItems: bool): Menu =
  ## `hasNewItems` offers what the original did not have.
  result = Menu(title: tr"Save Game & Options", items: listItems(OptionsItem))
  if not hasNewItems: result.items.setLen(ord(choicesItem))

# --- Start menu ---
# The first pages of the program: what to begin with, which leagues, and which saved game.

type
  StartItem* = enum
    newGameItem = "New Game", restoreItem = "Restore Game", deleteItem = "Delete Game"
    importDataItem = "Import Game Data", bestManagersItem = "Hall Of Fame"
    importItem = "Import Saved Game" ## which the original did not have, nor what follows
    choicesItem = "Game Options", editItem = "Edit Database"
  SlotNumber* = range[1..98] ## as far as the targets have numbers for them
  Slot* = object
    ## A place for a saved game.
    name*: string
    date*: Option[Date] ## the day in the game, if that is known
    isUsed*: bool
  Slots* = array[SlotNumber, Slot]

const
  slotsPerPage* = 7
  autosaveTarget* = 0 ## beside the slots
  (previousSlots*, nextSlots*) = (101, 102) ## targets that turn the pages
  startTargets*: array[StartItem, int] = [0, 4, 5, 6, 7, 8, 9, 10]
  newItems* = {importItem .. editItem}
  originalVersion = "9798 v2.93 GBR"
  (versionLeft, versionTop) = (5, 0)
  (folderRight, folderTop) = (635, 57)
  mostOfFolder = 600 ## of its path; the original's was never that long
  leaguesArea = area(156, 160, 327, 221)
  leaguesMargin = 2
  leaguesNoteArea = area(20, 390, 601, 20)
  (autosaveNoteArea, savedGamesArea) = (area(20, 398, 601, 20), area(20, 418, 601, 20))
  mostOfSavedGames = 440 ## of the path of their folder
  leaguesInOrder* = [england, italy, spain, germany, france, scotland, netherlands, portugal,
                     belgium].complete ## of their buttons
  titleOrder = [england, scotland, italy, germany, france, spain, netherlands, belgium,
                portugal].complete

func nameLeague(country: Country): string =
  case country
  of england: tr"English League"
  of scotland: tr"Scottish League"
  of germany: tr"German League"
  of france: tr"French League"
  of italy: tr"Italian League"
  of spain: tr"Spanish League"
  of netherlands: tr"Dutch League"
  of belgium: tr"Belgian League"
  of portugal: tr"Portuguese League"

func adjective(country: Country): string =
  case country
  of england: tr("English", context = "a game: English and Dutch Game")
  of scotland: tr("Scottish", context = "a game: English and Dutch Game")
  of germany: tr("German", context = "a game: English and Dutch Game")
  of france: tr("French", context = "a game: English and Dutch Game")
  of italy: tr("Italian", context = "a game: English and Dutch Game")
  of spain: tr("Spanish", context = "a game: English and Dutch Game")
  of netherlands: tr("Dutch", context = "a game: English and Dutch Game")
  of belgium: tr("Belgian", context = "a game: English and Dutch Game")
  of portugal: tr("Portuguese", context = "a game: English and Dutch Game")

func addFolder(page: var Page; path: string; room: int) =
  ## Which folder it is about. Of a long path the end says more.
  page.addNote(folderRight, folderTop, page.lettering.endOf(path, tiny, room), toLeft = true)

func addNotes(page: var Page; folder, version: string) =
  ## Which version of the program this is, and where it keeps its files. Without a `version` it is
  ## the original's page.
  page.addFolder(folder.readable, mostOfFolder)
  page.addNote(versionLeft, versionTop,
               if version == "": originalVersion else: "ChampyToo " & version)

func startPage*(lettering: Lettering; folder: string; additions: set[StartItem];
                version = ""; lacksDatabase = false): Page =
  ## What to begin with. The `additions` are items that the original did not have. Who
  ## `lacksDatabase` begins with bringing one. The page counts as another one when it is there, as
  ## then they begin with a new game.
  var menu = Menu(photo: managersPhoto, title: gameName, subtitle: tr"Options")
  for item, number in startTargets:
    if item notin newItems or item in additions:
      menu.items.add MenuItem(text: item.trName, number: number)
  result = menuPage(lettering, Game(), menu,
                    bottom = barButton(some(doneTarget), @[tr"Quit Program"], large))
  result.opening.isHome = true
  result.endsProgram = true
  if lacksDatabase:
    result.opening.start = some(startTargets[importDataItem])
    result.opening.screen.add "/no database"
  result.addNotes(folder, version)

func leaguesPage*(lettering: Lettering; chosen: set[Country]; folder: string;
                  version = ""): Page =
  ## The leagues that a new game can have. The target of each is its place in the list. Without a
  ## `version` it is the original's page, which does not tell what more leagues mean.
  result = newPage(lettering)
  result.addTitle(gameName)
  result.addSubtitle(tr"Choose Leagues to Run")
  result.addNotes(folder, version)
  result.addShade(leaguesArea)
  for number, row in leaguesArea.inside(leaguesMargin).rows(leaguesInOrder.len):
    let country = leaguesInOrder[number]
    result.addButton(row, tabButton(number, @[country.nameLeague], isShown = country in chosen,
                                    size = medium))
  if version != "":
    result.writeCentered(leaguesNoteArea,
                         [tr"More leagues bring more players, and the days take longer."],
                         style(small, white))
  result.addDone
  result.opening.start = some(0) # as at least one has to be chosen
  result.back = some(escapeTarget)

func describeGame*(leagues: set[Country]; hasSpace: bool): string =
  ## Such as `English, Scottish and Italian Game`. The original forgot the last space. The names of
  ## more leagues than it can have would not fit.
  if leagues.len > leaguesInOriginal:
    return trCount(leagues.len, "Game With {number} League", "Game With {number} Leagues",
                   number = numberWord(leagues.len).capitalizeAscii)
  var names: seq[string]
  for country in titleOrder:
    if country in leagues: names.add country.adjective
  if hasSpace: tr("{leagues} Game", leagues = joinNames(names)) else: joinNames(names) & "Game"

func listChoices*(slots: Slots; onlyUsed: bool): seq[int] =
  ## The slots with a game, or else whole pages with all of those and at least one that is free.
  var free = int(SlotNumber.high)
  result = @[]
  for number, slot in slots:
    if slot.isUsed: result.add number
    else: free = min(free, int(number))
  if onlyUsed: return
  let last = max(free, if result.len > 0: result[^1] else: 1)
  result = toSeq(1 .. countPages(last, slotsPerPage) * slotsPerPage)

func slotsPage*(lettering: Lettering; title: string; slots: Slots; choices: seq[int];
                pages: Pages; autosave = none(Slot); folder = ""): Page =
  ## One of the pages of these places for saved games. The first one has the autosave too, if there
  ## is one. The target of each place is its number. The page also tells the `folder` with the files
  ## if it has one.
  var menu = Menu(photo: anyPhoto, title: gameName, subtitle: title)
  func add(slot: Slot; number: int; notes: seq[string]) =
    let day = if slot.date.isSome: @[slot.date.get.shortDate] else: @[]
    menu.items.add MenuItem(text: slot.name, notes: notes & day, number: number)
  if autosave.isSome and pages.shown == 1: autosave.get.add(autosaveTarget, @[tr"Autosave"])
  for number in choices[pages.rowsShown(choices.len, slotsPerPage)]: slots[SlotNumber(number)].add(
      number, @[])
  result = menuPage(lettering, Game(), menu, bottom = cancelButton,
                    turners = if pages.count > 1: some((previousSlots, nextSlots))
                              else: none((int, int)))
  if autosave.isSome:
    result.writeCentered(autosaveNoteArea,
                         [tr("The autosave is kept when you quit and every five minutes, but " &
                             "not during a match.")],
                         style(small, white))
  if folder != "":
    result.writeCentered(savedGamesArea,
                         [tr("The saved games are in {folder}",
                             folder = lettering.endOf(folder, small, mostOfSavedGames))],
                         style(small, silver))
  result.back = some(doneTarget)

# --- Picking ---
# Pages to pick something from a list, such as one of the folders of the player's computer.

type
  PickRow* = object
    ## Something that can be picked.
    name*, note*: string
    isMarked*: bool ## It is what the player looks for among other rows, or has picked before.
    isFixed*: bool ## It is only there to be read.
  PickView* = object
    title*, subtitle*: string
    sections*: Sections ## of the page, if the list is one of them. Then there is no subtitle.
    advice*: string ## above the list
    path*: string ## of a folder, if the rows are what is in one
    heads*: array[2, string] ## of the columns, if it is to look like a table
    target*: string ## the folder that something is copied to, if it is about that
    corner*: string ## what a button above the list says, if there is one
    action*: string ## the same for another one, on the right
    canAct*: bool ## or else that one is gray
    rows*: seq[PickRow]
    pages*: Pages
    canCancel*: bool ## Nothing comes of it if the player leaves without having picked a row.

func adviceToImport*(): string =
  tr("You can add more with <{button}> in the first menu.", button = importDataItem.trName)

const
  firstPickTarget* = 2
  (cornerRow*, actionRow*) = (-1, -2)
    ## The player has pressed one of the buttons above the list, and not picked a row.
  actionTarget* = 97
  actionArea = area(520, 95, 101, 21)
  pickWeights = [3, 1]
  pathRoom = 480
  headHeight = 21
  aboveList = area(20, 104, 495, 16) ## The button for all is on the right of it.
  belowList = area(20, 423, 601, 18)

func addHeads(page: var Page; heads: array[2, string]) =
  ## As above a league table.
  for i, cell in headerCells(pickWeights, rowsPerPage + 1):
    page.addTextBox(area(cell.x, cell.y, cell.width, headHeight), heads[i], style(small, black),
                    box(gray))

func addRows(page: var Page; view: PickView) =
  ## Those that are on this page. In a table there is a line below those that only tell something.
  let isTable = view.heads != default(array[2, string])
  if isTable: page.addHeads(view.heads)
  let shown = view.pages.rowsShown(view.rows.len)
  var first = none(int)
  for i in shown:
    let row = view.rows[i]
    let line = i - shown.a
    let cells = if isTable: headerCells(pickWeights, rowsPerPage + 1, line + 1)
                else: pickWeights.cells(line)
    if not row.isFixed:
      let target = firstPickTarget + line
      page.addTarget(target, cells[0].upTo(cells[1]))
      if first.isNone: first = some(target)
    elif isTable and i < shown.b and not view.rows[i + 1].isFixed:
      let y = cells[0].y + cells[0].height
      page.addLine(listArea.x + 2, y, listArea.x + listArea.width - 3, y, cyan, isDashed = true)
    let color = if row.isMarked: softYellow elif row.isFixed: cyan else: silver
    page.writeLeft(cells[0], " " & row.name, style(if row.isFixed: small else: large, color))
    page.writeCentered(cells[1], [row.note],
                       style(small, if isTable and not row.isMarked: lightCyan else: color))
  if first.isSome: page.opening.start = first

func pickPage*(lettering: Lettering; view: PickView): Page =
  ## The targets of the rows that are shown are counted from `firstPickTarget`.
  result = listPage(lettering, Game(), view.title, titleColors, view.subtitle, view.pages,
                    leave = if view.canCancel: cancelButton else: doneButton, raised = 5)
  if view.path != "": result.addFolder(view.path, pathRoom)
  result.addCorner(view.corner)
  if view.action != "":
    result.addButton(actionArea, [view.action], if view.canAct: some(actionTarget) else: none(int),
                     style(tiny, if view.canAct: white else: gray),
                     box(if view.canAct: darkBlue else: darkGray))
    if view.canAct: result.opening.start = some(actionTarget)
  if view.canCancel: result.back = some(doneTarget)
  result.opening.screen = view.title
  if view.path != "": result.opening.screen.add " " & view.path # one for each folder
  result.writeLeft(aboveList, view.advice, style(small, white))
  if view.target != "":
    let folder = lettering.endOf(view.target, tiny, pathRoom)
    result.writeCentered(belowList, [tr("Files are imported to {folder}", folder = folder)],
                         style(tiny, white))
  result.addRows(view)
  if view.sections.tabs.len > 0:
    let pages = view.pages
    result.addSections(view.sections,
                       previousPage = if pages.shown > 1: some(previousTarget) else: none(int),
                       nextPage = if pages.shown < pages.count: some(nextTarget) else: none(int))
