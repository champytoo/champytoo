## Let the player begin a new game: which leagues, in which slot, under which name.

import std/[options, sequtils, setutils, strutils, times]
import ../../io/texts
import ../../sim/games
import ../../ui/[bars, database_faults, display, languages, names, notices, start_menu]
import ../../world/[creation, game_store]
import ../managers/new_managers
import ../typing
import game_shelf, menus, slots

type NewGameRules* = object
  ## Mistakes of the original:
  warnsOfSpace*: bool ## that the disk is full, when the player only wants to keep an old game
  runsTitleTogether*: bool ## as in `EnglishGame`

const stepTime = initDuration(milliseconds = 400) ## that the player is at least told of a step

func title(): string = newGameItem.trName

func noSpace(): Message =
  ## A bug of the original: it says so when the player does not want to lose the game that is there.
  Message(heading: title(), title: tr"Not Enough Space",
          text: tr("There is not enough space on the hard disk to create a new game. Each new " &
                   "game requires approximately 22.5 Megabytes of hard disk space."))

func noLeagues(): Message =
  Message(heading: gameName, title: tr"Error",
          text: tr("{game} must have at least one league selected to run.", game = gameName))

proc chooseLeagues*(display: Display; folder: string): Option[set[Country]] =
  ## The leagues that are played match by match, as many as the player likes; none if there is not
  ## even one, or if the player goes back.
  var chosen: set[Country]
  while true:
    display.show(leaguesPage(display.lettering, chosen, folder))
    let number = display.ask
    if number == escapeTarget: break
    elif number != doneTarget:
      let league = leaguesInOrder[number]
      chosen[league] = league notin chosen
    elif chosen != {}: return some(chosen)
    else:
      display.tell(noLeagues())
      break
  none(set[Country])

proc askForSlot(display: Display; shelf: GameShelf; leagues: set[Country];
                rules: NewGameRules): Option[SlotNumber] =
  ## Where to save the new game.
  let title = describeGame(leagues, hasSpace = not rules.runsTitleTogether)
  display.chooseSlot(shelf.readSlots, title, onlyUsed = false)

proc askForName(display: Display; slot: SlotNumber): Option[string] =
  ## What the player calls the new game.
  display.askForText(TextRequest(title: title(), prompt: tr"Please enter a name for this game",
                                 mostLetters: mostNameLetters,
                                 text: tr("Saved Game #{number}", number = slot)))

proc load(display: Display; shelf: GameShelf; name: string) =
  ## Create the game, and tell what is being done meanwhile.
  let news = tr("Creating <{name}> data", name = name)
  display.showBusy(Message(heading: title(), text: news, isLine: true), stepTime)
  shelf.beginNew
  for step in LoadingStep:
    if step notin emptySteps:
      display.showBusy(Message(heading: title(), title: news, text: step.trName, isLine: true),
                       stepTime)
    shelf.load(step)

proc prepare(display: Display; shelf: GameShelf; rules: NewGameRules;
             slot: SlotNumber): Option[string] =
  ## The name of the new game, if the player gives up what is in the slot and gives one.
  let before = shelf.readSlots[slot]
  if not before.isUsed or display.confirm(warnOfLoss(title(), before, isLine = true)):
    return display.askForName(slot)
  if rules.warnsOfSpace: display.tell(noSpace())
  none(string)

func describeMissing*(files: seq[string]): string =
  ## Which files there are not, on the page of a folder.
  trCount(files.len, "There is no file {files} here.", "There are no files {files} here.",
          files = files.mapIt(it.toUpperAscii).joinNames)

func describeMissing*(files: seq[string]; folder: string): string =
  ## Which files a new game needs that a folder does not have.
  trCount(files.len, "There is no file {files} in the folder <{folder}>.",
          "There are no files {files} in the folder <{folder}>.",
          files = files.mapIt(it.toUpperAscii).joinNames, folder = folder.readable)

func askForFiles(missing: seq[string]; folder: string): Message =
  ## How to add the clubs and players, which do not come with the program.
  let need = tr("A new game needs your copy of Championship Manager 97/98, which has the clubs " &
                "and the players.")
  let advice = tr("Choose <{button}> on the page before, and then the folder with your copy.",
                  button = changeFolderItem.trName)
  Message(heading: title(), title: tr"Files Are Missing",
          text: need & " " & missing.describeMissing(folder) & " >" & advice)

proc beginNewGame*(menus: Menus; shelf: GameShelf; rules: NewGameRules): bool =
  ## Create a game as the player wants it. False if they have changed their mind, or if there are
  ## no clubs and players.
  let display = menus.display
  let folder = shelf.folder
  let missing = shelf.missingFiles(folder)
  if missing.len > 0:
    display.tell(missing.askForFiles(folder))
    return false
  while true:
    let leagues = display.chooseLeagues(folder)
    if leagues.isNone: return false
    let faults = shelf.findFaults(leagues.get)
    if faults.len > 0:
      display.tell(faults.tellFaults(title(), folder.readable))
      return false
    shelf.keepLeagues(leagues.get)
    let slot = display.askForSlot(shelf, leagues.get, rules)
    shelf.store.slot = slot
    if slot.isNone: return false
    let name = display.prepare(shelf, rules, slot.get)
    if name.isNone: continue # with the leagues
    shelf.store.name(slot.get, name.get)
    display.load(shelf, name.get)
    menus.addManagers
    return true
