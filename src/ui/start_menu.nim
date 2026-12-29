## The first pages of the program: what to begin with, which leagues, and which saved game.

import std/[options, strutils]
import ../io/texts
import ../sim/games
import ../sim/competitions/leagues
import bars, languages, main_menu, menu, names, notices, number_words, page

type
  StartItem* = enum
    newGameItem = "New Game", restoreItem = "Restore Game", deleteItem = "Delete Game"
    changeFolderItem = "Change Directory", bestManagersItem = "Hall Of Fame"
    importItem = "Import Saved Game" ## which the original did not have, nor what follows
    choicesItem = "Game Options", editItem = "Edit Database"
  SlotNumber* = range[1..7]
  Slot* = object
    ## A place for a saved game.
    name*: string
    isUsed*: bool
  Slots* = array[SlotNumber, Slot]

const
  autosaveTarget* = 0 ## beside the slots
  startTargets*: array[StartItem, int] = [0, 4, 5, 6, 7, 8, 9, 10]
  newItems* = {importItem .. editItem}
  version = "9798 v2.93 GBR"
  (versionLeft, versionTop) = (5, 0)
  (folderRight, folderTop) = (635, 57)
  mostOfFolder = 600 ## of its path; the original's was never that long
  leaguesArea = area(156, 160, 327, 221)
  leaguesMargin = 2
  leaguesInOrder*: array[9, Country] = [england, italy, spain, germany, france, scotland,
                                        netherlands, portugal, belgium] ## of their buttons
  titleOrder = [england, scotland, italy, germany, france, spain, netherlands, belgium, portugal]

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

func addNotes(page: var Page; folder: string) =
  ## Which version of the game this is, and where it keeps its files.
  page.addNote(folderRight, folderTop, page.lettering.endOf(folder.readable, tiny, mostOfFolder),
               toLeft = true)
  page.addNote(versionLeft, versionTop, version)

func startPage*(lettering: Lettering; folder: string; additions: set[StartItem]): Page =
  ## What to begin with. The `additions` are items that the original did not have.
  var menu = Menu(photo: managersPhoto, title: gameName, subtitle: tr"Options")
  for item, number in startTargets:
    if item notin newItems or item in additions:
      menu.items.add MenuItem(text: item.trName, number: number)
  result = menuPage(lettering, Game(), menu,
                    bottom = barButton(some(doneTarget), @[tr"Quit Program"], large))
  result.opening.isHome = true
  result.endsProgram = true
  result.addNotes(folder)

func leaguesPage*(lettering: Lettering; chosen: set[Country]; folder: string): Page =
  ## The leagues that a new game can have. The target of each is its place in the list.
  result = newPage(lettering)
  result.addTitle(gameName)
  result.addSubtitle(tr"Choose Leagues to Run")
  result.addNotes(folder)
  result.addShade(leaguesArea)
  for number, row in leaguesArea.inside(leaguesMargin).rows(leaguesInOrder.len):
    let country = leaguesInOrder[number]
    let isChosen = country in chosen
    result.addButton(row, barButton(some(number), @[country.nameLeague], medium,
                                    color = if isChosen: softYellow else: silver,
                                    background = if isChosen: darkGray else: gray))
  result.addDone
  result.opening.start = some(0)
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

func slotsPage*(lettering: Lettering; title: string; slots: Slots; onlyUsed: bool;
                autosave = none(string)): Page =
  ## The places for saved games, after the autosave if it has something to say. The target of each
  ## is its number.
  var menu = Menu(photo: anyPhoto, title: gameName, subtitle: title)
  if autosave.isSome: menu.items.add MenuItem(text: autosave.get, number: autosaveTarget)
  for number, slot in slots:
    if slot.isUsed or not onlyUsed: menu.items.add MenuItem(text: slot.name, number: number)
  result = menuPage(lettering, Game(), menu, bottom = cancelButton)
  result.back = some(doneTarget)
