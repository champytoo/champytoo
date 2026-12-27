## A display of the host for a world. Some pages choose a photo by chance, with the random numbers
## of the game, which are the world's then.

import std/options
import host/[computer, live_random, page_display]
import ui/[display, letters, page]
import world/worlds

type LuckyDisplay = ref object of Display
  screen: Computer
  world: World
  shown: Display

proc newLuckyDisplay*(screen: Computer; world: World): Display =
  let shown = screen.newHostDisplay
  LuckyDisplay(screen: screen, world: world, shown: shown, lettering: shown.lettering)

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

method isPressed(display: LuckyDisplay): bool = display.shown.isPressed

method waitForRelease(display: LuckyDisplay) = display.shown.waitForRelease

method askForKey(display: LuckyDisplay; typed: string): TypedKey = display.shown.askForKey(typed)

method addNote(display: LuckyDisplay; page: Page; area: Area) = display.shown.addNote(page, area)

method pressedKey(display: LuckyDisplay): Option[char] = display.shown.pressedKey

method finish(display: LuckyDisplay) = display.shown.finish

method ask(display: LuckyDisplay; ignored: Option[int]): int =
  ## Something may have been left to chance since the page was shown.
  display.screen.memory.writeRandom(display.world.random)
  display.shown.ask(ignored)

method address(display: LuckyDisplay; message: Message; answers: Answers): Letter =
  display.shown.address(message, answers)

method isTold(display: LuckyDisplay; message: Message): bool = display.shown.isTold(message)
