## What all menus share: the game, where it is saved, choosing from a list, typing, and asking to
## save.

import std/[algorithm, options, sequtils]
from std/strutils import strip
from std/unicode import cmpRunesIgnoreCase
import ../../sim/[bugs, games, teams]
import ../../sim/teams/team_search
import ../../ui/[display, languages, list_pages, menus, notices, page, page_parts, typing]
import ../../world/[game_store, worlds]
import ../doors
import ../teams/team_pages

export bugs

type Menus* = ref object
  world*: World
  store*: GameStore
  display*: Display
  doors*: Doors
  beforeMenu*: proc () {.gcsafe.} ## done each time that the main menu opens, also after a page
  isDayByDay*: bool ## Did the player only want to go on to the next day, when the menu closed?
  hasNewItems*: bool ## Do the menus offer what the original did not have?
  version*: string ## of the program, or "" if they are to say what the original's do
  kept*: set[Bug] ## of the original that stay

proc newMenus*(world: World; store: GameStore; display: Display; doors: Doors;
               kept: set[Bug] = {}; beforeMenu: proc () {.gcsafe.} = nil): Menus =
  Menus(world: world, store: store, display: display, doors: doors, kept: kept,
        beforeMenu: beforeMenu, hasNewItems: true)

template game*(menus: Menus): untyped = menus.world.game

proc chooseOwnTeam*(menus: Menus): Option[ClubId] =
  ## Let a person choose the team that they lead.
  menus.display.chooseTeam(menus.game, TeamRequest(kind: humanTeams)).team

template tellProblem(menus: Menus; action: untyped) =
  ## Let the player know if the game cannot be saved.
  try: action
  except SavedGameError as error:
    menus.display.tell(Message(heading: gameName, title: tr"Save Game", text: error.msg))

proc save*(menus: Menus; isSilent: bool) =
  ## Save the game. If that is silent, nobody leads a team, and the file can wait.
  if not isSilent:
    let name = menus.store.nameOf(menus.store.slot.get)
    menus.display.showBusy(tellSaving(name), noticeableTime)
    menus.tellProblem: menus.store.save(menus.world)
  else: menus.store.saveLater(menus.world)

proc finishSaving*(menus: Menus) =
  ## Write what was saved silently as soon as somebody leads a team again, and tell the player if
  ## that could not be written the last time.
  if menus.game.hasLeader: menus.store.writeWaiting
  menus.tellProblem: menus.store.checkSlot

proc quitUnsaved*(menus: Menus) =
  ## Leave the game without saving it, if the player is sure.
  if menus.display.confirm(Message(heading: gameName, title: quitItem.trName, isLine: true,
      text: tr"Quit without saving and return to the first menu?")):
    menus.doors.quitGame()

# --- Choosing from a list ---

type Picked* = object
  row*: int ## of the list, or `cornerRow` or `actionRow`
  isButton*: bool ## Was it the button beside the row?

proc pickOrPress*(display: Display; view: PickView;
                  describe: proc (row: int): string {.gcsafe.} = nil): Option[Picked] =
  ## A row of a list, or the button beside it; none if the player leaves the list. If it takes long
  ## to find out what to note on a row, `describe` does that when the row is shown for the first
  ## time.
  var view = view
  view.pages = Pages(shown: 1, count: view.rows.len.countPages)
  result = none(Picked)
  while result.isNone:
    if describe != nil:
      for i in view.pages.rowsShown(view.rows.len):
        if view.rows[i].note == "": view.rows[i].note = describe(i)
    display.show(pickPage(display.lettering, view))
    let number = display.ask
    if number == doneTarget: return
    if number == cornerTarget: return some(Picked(row: cornerRow))
    if number == actionTarget: return some(Picked(row: actionRow))
    if not view.pages.turn(display, number):
      let isButton = number >= firstRowButtonTarget
      let line = number - (if isButton: firstRowButtonTarget else: firstPickTarget)
      result = some(Picked(row: view.pages.rowsShown(view.rows.len).a + line, isButton: isButton))

proc pick*(display: Display; view: PickView): Option[int] =
  ## The same for a list without such buttons.
  display.pickOrPress(view).map(proc (picked: Picked): int = picked.row)

# --- Typing ---

const
  mostNameLetters* = 20 ## in the name of a person or a game
  mostFolderLetters* = 1000 ## where the original had room for 40

type TypedText* = object
  text*: string
  isGivenUp: bool

proc typeText*(display: Display; request: TextRequest; game = Game()): TypedText =
  ## Let the player type a text, or change one. It is drawn anew with each key that changes it. When
  ## they give up, the text is what they had typed.
  var help = display.typingHelp
  display.show(typingPage(display.lettering, game, request, help))
  result = TypedText(text: request.text)
  while true:
    let key = display.askForKey(result.text)
    if key.ends(result.text, request):
      result.isGivenUp = key.kind == givesUp
      break
    if display.typingHelp != help:
      help = display.typingHelp
      display.change(changedHelp(display.lettering, request, help))
    let text = result.text.press(key, request.mostLetters)
    if text != result.text:
      result.text = text
      display.change(typedText(display.lettering, request, text, help))
  for part in [emptyField, emptyHelp]: display.forget(part)

proc askForText*(display: Display; request: TextRequest; game = Game()): Option[string] =
  ## The text that the player types, or none if they give up.
  let typed = display.typeText(request, game)
  if typed.isGivenUp: none(string) else: some(typed.text)

# --- Save questions ---
# When the game is saved, and what the player is asked or told about it first.

type SaveOccasion* = enum
  ## Why the game is saved.
  fourWeeksLater, beforeStatistics, afterStatistics

func about(text: string): Message = Message(heading: gameName, title: tr"Save Game", text: text)

proc isSavingMeant*(display: Display; occasion: SaveOccasion): bool =
  ## Whether to save the game. Asks the player if need be.
  case occasion
  of fourWeeksLater:
    result = display.confirm(about(tr"It is now four weeks since you last saved the game data." &
      " >" & tr"Save game now ?"))
  of beforeStatistics:
    result = display.confirm(about(tr"The computer is now going to update some in-game stats." &
      " >" & tr"Save game now ?"))
  of afterStatistics:
    display.tell(about(tr("The in-game stats have now been updated. The computer is now going " &
      "to save the game data.")))
    result = true

# --- Presets ---
# What the player keeps under a name, to use it again in any of their games.

const mostPresetLetters = 30

func isSameName(name, other: string): bool = cmpRunesIgnoreCase(name, other) == 0

proc namePreset*(display: Display; game: Game; title: string; names: seq[string];
                 last: string): Option[string] =
  ## Let the player type a name for something to keep. That of the preset that they used last is
  ## there already, so that they can change it. None if they give up, or do not want to replace the
  ## one that has this name.
  let typed = display.askForText(TextRequest(title: tr"Save Preset",
    prompt: tr"Please enter a name for this preset", mostLetters: mostPresetLetters, text: last,
    needsText: true, hidesKeys: true), game)
  if typed.isNone: return none(string)
  let name = typed.get.strip
  for before in names:
    if before.isSameName(name) and not display.confirm(Message(heading: title, isLine: true,
        text: tr("Replace the preset <{name}> ?", name = before))): return none(string)
  some(name)

func put*[Preset](presets: var seq[Preset]; preset: Preset) =
  ## Keep it in the order of the names, and in place of the one that has the same name.
  presets.keepItIf(not it.name.isSameName(preset.name))
  presets.add preset
  presets.sort(func (one, other: Preset): int = cmpRunesIgnoreCase(one.name, other.name))

proc confirmDeleting*(display: Display; title, name: string): bool =
  display.confirm(Message(heading: title, isLine: true,
                          text: tr("Delete the preset <{name}> ?", name = name)))
