## What all menus share: the game, where it is saved, turning pages, typing, and asking to save.

import std/options
import ../../sim/[bugs, games]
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
  kept*: set[Bug] ## of the original that stay

proc newMenus*(world: World; store: GameStore; display: Display; doors: Doors;
               kept: set[Bug] = {}; beforeMenu: proc () {.gcsafe.} = nil): Menus =
  Menus(world: world, store: store, display: display, doors: doors, kept: kept,
        beforeMenu: beforeMenu, hasNewItems: true)

template game*(menus: Menus): untyped = menus.world.game

proc chooseOwnTeam*(menus: Menus): Option[ClubId] =
  ## Let a person choose the team that they lead.
  menus.display.chooseTeam(menus.game, TeamRequest(kind: humanTeams)).team

proc save*(menus: Menus; isSilent: bool) =
  ## Save the game. If that is silent, nobody is there to be told.
  if not isSilent:
    let name = menus.store.nameOf(menus.store.slot.get)
    menus.display.showBusy(tellSaving(name), noticeableTime)
  try: menus.store.save(menus.world)
  except SavedGameError as error:
    menus.display.tell(Message(heading: gameName, title: tr"Save Game", text: error.msg))

# --- Page turning ---

proc browse*(display: Display; count: int; makePage: proc (pages: Pages): Page {.gcsafe.};
             first = 1) =
  ## Show the pages until the player leaves them. Each is made anew when it is shown.
  var pages = Pages(shown: first, count: count)
  while true:
    display.show(makePage(pages))
    var number = display.ask
    while number == previousTarget and pages.shown == 1 or
        number == nextTarget and pages.shown == count:
      number = display.ask
    case number
    of doneTarget: return
    of previousTarget: dec pages.shown
    of nextTarget: inc pages.shown
    else: discard # the page of a club or a player was open

proc turn*(pages: var Pages; number: int): bool =
  ## Go to another page of a list, if this is one of the buttons for that.
  result = number in [previousTarget, nextTarget]
  if number == previousTarget: pages.shown = max(pages.shown - 1, 1)
  elif number == nextTarget: pages.shown = min(pages.shown + 1, pages.count)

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
    if not view.pages.turn(number):
      result = some(view.pages.rowsShown(view.rows.len).a + number - firstPickTarget)

# --- Typing ---

const
  mostNameLetters* = 20 ## in the name of a person or a game
  mostFolderLetters* = 1000 ## where the original had room for 40

type TypedText = object
  text: string
  isGivenUp: bool ## with the Escape key

proc typeText(display: Display; request: TextRequest; game: Game): TypedText =
  ## Draw the text anew with each key that changes it, until it is done.
  display.show(typingPage(display.lettering, game, request))
  result.text = request.text
  var isDone = false
  while not isDone:
    let key = display.askForKey(result.text)
    case key.kind
    of accepts, givesUp:
      result.isGivenUp = key.kind == givesUp
      isDone = true
    of addsLetter, takesLetter:
      let text = result.text.press(key, request.mostLetters)
      if text != result.text:
        result.text = text
        display.change(typedText(display.lettering, text))
  display.forget(emptyField)

proc letType*(display: Display; request: TextRequest; game = Game()): string =
  ## Let the player type a text, or change one. When they press Escape it is what they had typed.
  display.typeText(request, game).text

proc askForText*(display: Display; request: TextRequest; game = Game()): Option[string] =
  ## The same, but none if they press Escape.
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
