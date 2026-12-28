## A display in front of which everything is done again that a log knows of.

import std/[options, times]
import display_logs
import app/desk
import offices/doors
import ui/[display, letters, lettering, page]
import world/worlds except Desk

type ReplayDisplay* = ref object of Display
  log: DisplayLog
  world: World ## whose luck decides on photos
  desk: Desk
  doors: Doors ## for names that are clicked

const opened = {teamOpened, playerOpened, managerOpened}

func newReplayDisplay*(lettering: Lettering; log: DisplayLog; world: World): ReplayDisplay =
  ReplayDisplay(lettering: lettering, log: log, world: world)

proc connect*(display: ReplayDisplay; desk: Desk; doors: Doors) =
  (display.desk, display.doors) = (desk, doors)

proc takeLuck(display: ReplayDisplay) =
  if display.log.isNext({luckChanged}):
    display.world.random = Random(state: uint32(display.log.take({luckChanged}).value))

proc openNames(display: ReplayDisplay) =
  ## Show the pages of those whose names were clicked meanwhile.
  while display.log.isNext(opened):
    let event = display.log.take(opened)
    case event.kind
    of teamOpened: display.doors.openSquad(ClubId(event.value))
    of playerOpened: display.doors.openPlayer(PlayerId(event.value))
    of managerOpened: display.doors.openManager(ManagerId(event.value))
    else: discard

proc takeClick(display: ReplayDisplay): Option[int] =
  display.openNames
  let event = display.log.take({clicked, nothingClicked})
  if event.kind == clicked: some(event.value) else: none(int)

proc takeAnswer(display: ReplayDisplay): bool =
  display.openNames
  display.log.take({answeredYes, answeredNo}).kind == answeredYes

method show(display: ReplayDisplay; page: Page) = display.takeLuck

method change(display: ReplayDisplay; page: Page) = discard

method addNote(display: ReplayDisplay; page: Page; area: Area) = discard

method forget(display: ReplayDisplay; number: int) = discard

method finish(display: ReplayDisplay) = discard

method letPlayersOpen(display: ReplayDisplay; canOpen: bool) = discard

method letClubsOpen(display: ReplayDisplay; canOpen: bool) = discard

method waitForRelease(display: ReplayDisplay) = discard

method letPass(display: ReplayDisplay; time: Duration) = discard

method showPhoto(display: ReplayDisplay; photo: Photo; longest: Duration) = discard

method ask(display: ReplayDisplay; ignored: Option[int]): int = display.takeClick.get

method askFor(display: ReplayDisplay; patience: Option[Duration]): Option[int] = display.takeClick

method look(display: ReplayDisplay): Option[int] = display.takeClick

method askWhereDropped(display: ReplayDisplay; ranges: DragRanges): Option[int] =
  result = display.takeClick
  display.takeLuck

method isDraggable(display: ReplayDisplay; number: int): bool = display.takeAnswer

method wasRightButton(display: ReplayDisplay): bool = display.takeAnswer

method wasLeftHalf(display: ReplayDisplay): bool = display.takeAnswer

method isPressed(display: ReplayDisplay): bool = display.takeAnswer

method isTold(display: ReplayDisplay; message: Message): bool = display.takeAnswer

method pressedKey(display: ReplayDisplay): Option[char] =
  let click = display.takeClick
  if click.isSome: some(char(click.get)) else: none(char)

method askForKey(display: ReplayDisplay; typed: string): TypedKey = display.log.takeKey

method time(display: ReplayDisplay): Duration = display.log.takeTime

method address(display: ReplayDisplay; message: Message; answers: Answers): Letter =
  display.desk.address(message, answers)
