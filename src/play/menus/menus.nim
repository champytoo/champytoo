## What all menus share: the game, where it is saved, turning pages, typing, and asking to save.

import std/options
import ../../sim/[bugs, games, teams]
import ../../sim/teams/team_kinds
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

# --- Page turning ---

proc turn*(pages: var Pages; display: Display; number: int): bool =
  ## Go to another page of a list, if this is one of the buttons for that.
  result = number in [previousTarget, nextTarget]
  if result:
    let step = if number == nextTarget: 1 else: -1
    pages.shown = display.turnPage(pages.shown, pages.count, step)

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

proc pick*(display: Display; view: PickView): Option[int] =
  ## A row of a list, or `cornerRow` or `actionRow`; none if the player leaves it.
  var view = view
  view.pages = Pages(shown: 1, count: view.rows.len.countPages)
  result = none(int)
  while result.isNone:
    display.show(pickPage(display.lettering, view))
    let number = display.ask
    if number == doneTarget: return
    if number == cornerTarget: return some(cornerRow)
    if number == actionTarget: return some(actionRow)
    if not view.pages.turn(display, number):
      result = some(view.pages.rowsShown(view.rows.len).a + number - firstPickTarget)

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
      display.change(changedHelp(display.lettering, help))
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
    result = display.confirm(about(tr("The computer is now going to update some in-game " &
      "stats. This may take a few minutes depending on the speed of your computer.") & " >" &
      tr"Save game now ?"))
  of afterStatistics:
    display.tell(about(tr("The in-game stats have now been updated. The computer is now going " &
      "to save the game data.")))
    result = true
