## What all menus share: the game, where it is saved, and the ways to the pages that they lead to.

import std/options
import ../mode/team_choice
import ../sim/team_kinds
import ../ui/[display, notices]
import ../world/[game_store, saved_games, worlds]
import doors

type FrontOffice* = ref object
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
  lacksSpace*: bool ## Nobody can join once 400 managers have been in the game.

proc newFrontOffice*(world: World; store: GameStore; display: Display; doors: Doors;
                     beforeMenu: proc () {.gcsafe.} = nil): FrontOffice =
  FrontOffice(world: world, store: store, display: display, doors: doors, beforeMenu: beforeMenu,
              hasChoices: true)

template game*(office: FrontOffice): untyped = office.world.game

proc chooseOwnTeam*(office: FrontOffice): Option[ClubId] =
  ## Let a person choose the team that they lead.
  office.display.chooseTeam(office.game, TeamRequest(kind: humanTeams)).team

proc save*(office: FrontOffice; isSilent: bool) =
  ## Save the game. If that is silent, nobody is there to be told.
  if not isSilent:
    let name = office.store.nameOf(office.store.slot.get)
    office.display.showBusy(tellSaving(name), noticeableTime)
  try: office.store.save(office.world)
  except SavedGameError as error:
    office.display.tell(Message(heading: gameName, title: "Save Game", text: error.msg))
