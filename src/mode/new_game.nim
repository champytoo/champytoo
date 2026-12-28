## Let the player begin a new game: which leagues, in which slot, under which name.

import std/[options, sequtils, setutils, strutils, times]
import ../io/texts
import ../sim/[games, leagues]
import ../ui/[bars, display, names, notices, number_words, start_menu]
import front_office, game_shelf, new_managers, slots, typing

type NewGameRules* = object
  isAutomatic*: bool ## nobody plays, and nobody is asked for what can be guessed
  warnsOfSpace*: bool ## that the disk is full, when the player only wants to keep an old game
  runsTitleTogether*: bool ## as in `EnglishGame`

const
  title = "New Game"
  stepTime = initDuration(milliseconds = 400) ## that the player is at least told of a step

  # A bug of the original: it says so when the player does not want to lose the game that is there.
  noSpace = Message(heading: title, title: "Not Enough Space",
                    text: "There is not enough space on the hard disk to create a new game. Each " &
                      "new game requires approximately 22.5 Megabytes of hard disk space.")

func describeWrongChoice(leagues: set[Country]): Message =
  let count = if leagues.len == 0: "none" else: numberWords[leagues.len]
  Message(heading: gameName, title: "Error",
          text: "This 16MB version of $1 must have between $2 and $3 leagues selected to run. " %
            [gameName, numberWords[fewestLeagues], numberWords[mostLeagues]] &
            "You have selected " & count & ".")

proc chooseLeagues*(display: Display; folder: string): Option[set[Country]] =
  ## The leagues that are played match by match; none if the choice is impossible, or if the player
  ## goes back.
  var chosen: set[Country]
  while true:
    display.show(leaguesPage(display.lettering, chosen, folder))
    let number = display.ask
    if number == escapeTarget: break
    elif number != doneTarget:
      let league = leaguesInOrder[number]
      chosen[league] = league notin chosen
    elif chosen.isPossible: return some(chosen)
    else:
      display.tell(describeWrongChoice(chosen))
      break
  none(set[Country])

proc askForSlot(display: Display; shelf: GameShelf; leagues: set[Country];
                rules: NewGameRules): Option[SlotNumber] =
  ## Where to save the new game.
  if rules.isAutomatic: return some(SlotNumber.low)
  let title = describeGame(leagues, hasSpace = not rules.runsTitleTogether)
  display.chooseSlot(shelf.readSlots, title, onlyUsed = false)

proc askForName(display: Display; slot: SlotNumber; isAutomatic: bool): Option[string] =
  ## What the player calls the new game.
  let usualName = "Saved Game #" & $slot
  if isAutomatic: return some(usualName)
  display.askForText(TextRequest(title: title, prompt: "Please enter a name for this game",
                                 mostLetters: mostNameLetters, text: usualName))

proc load(display: Display; shelf: GameShelf; slot: SlotNumber; name: string) =
  ## Create the game, and tell what is being done meanwhile.
  display.showBusy(Message(heading: title, text: "Creating <" & name & "> data", isLine: true),
                   stepTime)
  shelf.beginLoading(isNew = true)
  for step in LoadingStep:
    if step notin emptySteps:
      display.showBusy(Message(heading: title, title: "Creating <" & name & "> data",
                               text: $step, isLine: true), stepTime)
    shelf.load(slot, step)

proc prepare(display: Display; shelf: GameShelf; rules: NewGameRules;
             slot: SlotNumber): Option[string] =
  ## The name of the new game, if the player gives up what is in the slot and gives one.
  let before = shelf.readSlots[slot]
  if not before.isUsed or display.confirm(warnOfLoss(title, before, isLine = true)):
    return display.askForName(slot, rules.isAutomatic)
  if rules.warnsOfSpace: display.tell(noSpace)
  none(string)

func describeMissing*(files: seq[string]; folder: string): string =
  ## Which files a new game needs that a folder does not have.
  (if files.len == 1: "There is no file " else: "There are no files ") &
    files.mapIt(it.toUpperAscii).joinNames & " in the folder <" & folder.readable & ">."

func askForFiles(missing: seq[string]; folder: string): Message =
  ## How to add the clubs and players, which do not come with the program.
  Message(heading: title, title: "Files Are Missing",
          text: "A new game needs your copy of Championship Manager 97/98, which has the clubs " &
            "and the players. " & missing.describeMissing(folder) & " >Choose <" &
            $changeFolderItem & "> on the page before, and then the folder with your copy.")

proc beginNewGame*(office: FrontOffice; shelf: GameShelf; rules: NewGameRules): bool =
  ## Create a game as the player wants it. False if they have changed their mind, or if there are
  ## no clubs and players.
  let display = office.display
  let missing = shelf.missingFiles(shelf.readFolder)
  if missing.len > 0:
    display.tell(missing.askForFiles(shelf.readFolder))
    return false
  while true:
    let leagues = display.chooseLeagues(shelf.readFolder)
    if leagues.isNone: return false
    shelf.keepLeagues(leagues.get)
    let slot = display.askForSlot(shelf, leagues.get, rules)
    shelf.choose(slot)
    if slot.isNone: return false
    let name = display.prepare(shelf, rules, slot.get)
    if name.isNone: continue # with the leagues
    shelf.nameSlot(slot.get, name.get)
    display.load(shelf, slot.get, name.get)
    if not rules.isAutomatic: office.addManagers
    return true
