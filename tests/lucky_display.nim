## A display of the host for a world. Some pages choose a photo by chance, with the random numbers
## of the game, which are the world's then.

import std/[options, tables, times]
import app/desk
import host/[computer, page_display]
import original_saves/live_random
import ui/[display, letters, page]
import world/worlds except Desk

type LuckyDisplay* = ref object of Display
  desk*: Desk ## that knows the world, or else the screen's game is asked
  titles*: CountTable[string] ## of the messages that were shown
  lastTitle*: string
  screen: Computer
  world: World
  shown: Display

proc newLuckyDisplay*(screen: Computer; world: World): LuckyDisplay =
  let shown = screen.newHostDisplay
  LuckyDisplay(screen: screen, world: world, shown: shown, lettering: shown.lettering)

proc passLuck(display: LuckyDisplay) =
  ## Something may have been left to chance since the page was shown.
  display.screen.memory.writeRandom(display.world.random)

method show(display: LuckyDisplay; page: Page) =
  display.screen.memory.writeRandom(display.world.random)
  display.shown.show(page)
  display.world.random = display.screen.memory.readRandom

method change(display: LuckyDisplay; page: Page) = display.shown.change(page)

method forget(display: LuckyDisplay; number: int) = display.shown.forget(number)

method letPlayersOpen(display: LuckyDisplay; canOpen: bool) = display.shown.letPlayersOpen(canOpen)

method letClubsOpen(display: LuckyDisplay; canOpen: bool) = display.shown.letClubsOpen(canOpen)

method wasRightButton(display: LuckyDisplay): bool = display.shown.wasRightButton

method wasLeftHalf(display: LuckyDisplay): bool = display.shown.wasLeftHalf

method isPressed(display: LuckyDisplay): bool =
  display.passLuck
  display.shown.isPressed

method waitForRelease(display: LuckyDisplay) = display.shown.waitForRelease

method askForKey(display: LuckyDisplay; typed: string): TypedKey = display.shown.askForKey(typed)

method addNote(display: LuckyDisplay; page: Page; area: Area) = display.shown.addNote(page, area)

method pressedKey(display: LuckyDisplay): Option[char] =
  display.passLuck
  display.shown.pressedKey

method finish(display: LuckyDisplay) = display.shown.finish

method ask(display: LuckyDisplay; ignored: Option[int]): int =
  display.passLuck
  display.shown.ask(ignored)

method askFor(display: LuckyDisplay; patience: Option[Duration]): Option[int] =
  display.passLuck
  display.shown.askFor(patience)

method look(display: LuckyDisplay): Option[int] =
  display.passLuck
  display.shown.look

method askWhereDropped(display: LuckyDisplay; ranges: DragRanges): Option[int] =
  ## While something is dragged the original draws random numbers, whatever for.
  result = display.shown.askWhereDropped(ranges)
  display.world.random = display.screen.memory.readRandom

method isDraggable(display: LuckyDisplay; number: int): bool = display.shown.isDraggable(number)

method time(display: LuckyDisplay): Duration =
  display.passLuck
  display.shown.time

method letPass(display: LuckyDisplay; time: Duration) =
  display.passLuck
  display.shown.letPass(time)

method showPhoto(display: LuckyDisplay; photo: Photo; longest: Duration) =
  display.shown.showPhoto(photo, longest)

method address(display: LuckyDisplay; message: Message; answers: Answers): Letter =
  display.lastTitle = message.title
  display.titles.inc message.title
  if display.desk != nil: display.desk.address(message, answers)
  else: display.shown.address(message, answers)

method isTold(display: LuckyDisplay; message: Message): bool = display.shown.isTold(message)
