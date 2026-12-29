## What all menus share: the game, where it is saved, turning pages, typing, and asking to save.

import std/options
import ../../sim/games
import ../../sim/teams/team_kinds
import ../../ui/[display, languages, list_pages, notices, page, page_parts, typing]
import ../../world/[game_store, worlds]
import ../doors
import ../teams/team_pages

# --- Menus ---
# What all menus share: the game, where it is saved, and the ways to the pages that they lead to.

type Menus* = ref object
  world*: World
  store*: GameStore
  display*: Display
  doors*: Doors
  beforeMenu*: proc () {.gcsafe.} ## done each time that the main menu opens, also after a page
  hasChoices*: bool ## Can the player see what was decided before the game began?
  # Mistakes of the original:
  keepsWrongYear*: bool ## in the lists of transfers, once the player has gone back beyond January
  writesWrongPlaces*: bool ## `111st` and the like
  overflowsTrust*: bool ## After much success the job of a manager is less safe.
  lacksSpace*: bool
    ## Nobody can join if sixteen people play, or once 400 managers have been in the game.

proc newMenus*(world: World; store: GameStore; display: Display; doors: Doors;
               beforeMenu: proc () {.gcsafe.} = nil): Menus =
  Menus(world: world, store: store, display: display, doors: doors, beforeMenu: beforeMenu,
        hasChoices: true)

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
# Turning the pages of a list.

proc browse*(display: Display; count: int; makePage: proc (pages: Pages): Page {.gcsafe.}) =
  ## Show the pages until the player leaves them. Each is made anew when it is shown.
  var pages = Pages(shown: 1, count: count)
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

# --- Typing ---
# Let the player type a text.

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
  silently, wanted, fourWeeksLater, beforeStatistics, afterStatistics

func about(text: string): Message = Message(heading: gameName, title: tr"Save Game", text: text)

proc isSavingMeant*(display: Display; occasion: SaveOccasion): bool =
  ## Whether to save the game. Asks the player if need be.
  case occasion
  of silently, wanted: result = true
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
