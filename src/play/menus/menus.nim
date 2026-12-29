## What all menus share: the game, where it is saved, and the ways to the pages that they lead to.

import std/options
import ../../sim/teams/team_kinds
import ../../ui/[display, languages, notices]
import ../../world/[game_store, saved_games, worlds]
import ../teams/team_choice
import ../doors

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
