## A display of the host for a world. Some pages choose a photo by chance, with the random numbers
## of the game, which are the world's then.

import std/[options, strutils, tables, times]
import app/desk
import display_logs
import host/[clock, computer, live_random, page_display]
import ui/[display, letters, page]
import world/worlds except Desk

type LuckyDisplay* = ref object of Display
  desk*: Desk ## that knows the world, or else the screen's game is asked
  titles*: CountTable[string] ## of the messages that were shown
  lastTitle*, lastText*: string
  turnsBackClock*: bool
    ## Each minute of a match begins at the same time. The original looks at its clock at other
    ## moments too, and a wait can take one look more or less depending on when it began.
  hasLooked: bool ## for a click, since somebody last asked for the time
  log*: DisplayLog ## of all that is done, if it is to be kept
  screen: Computer
  world: World
  shown: Display

proc turnBack*(clock: var Clock) =
  ## Let the program have run for only a minute. The original's clock begins anew after twelve
  ## hours, and whoever waits then waits for ever.
  let minute = initDuration(minutes = 1)
  clock.continueFrom(($clock).split[0] & " " & $minute.inNanoseconds)

proc newLuckyDisplay*(screen: Computer; world: World): LuckyDisplay =
  let shown = screen.newHostDisplay
  LuckyDisplay(screen: screen, world: world, shown: shown, lettering: shown.lettering)

proc passLuck(display: LuckyDisplay) =
  ## Something may have been left to chance since the page was shown.
  display.screen.memory.writeRandom(display.world.random)

proc takeLuck(display: LuckyDisplay) =
  ## Go on with what the page has left of it.
  let random = display.screen.memory.readRandom
  if random != display.world.random: display.log.note(luckChanged, int(random.state))
  display.world.random = random

template noted(display: LuckyDisplay; question: untyped): untyped =
  ## The answer of the screen, written down.
  let answer = question
  display.log.note(answer)
  answer

method show(display: LuckyDisplay; page: Page) =
  display.passLuck
  display.shown.show(page)
  display.takeLuck

method change(display: LuckyDisplay; page: Page) = display.shown.change(page)

method forget(display: LuckyDisplay; number: int) = display.shown.forget(number)

method letPlayersOpen(display: LuckyDisplay; canOpen: bool) = display.shown.letPlayersOpen(canOpen)

method letClubsOpen(display: LuckyDisplay; canOpen: bool) = display.shown.letClubsOpen(canOpen)

method wasRightButton(display: LuckyDisplay): bool = display.noted(display.shown.wasRightButton)

method wasLeftHalf(display: LuckyDisplay): bool = display.noted(display.shown.wasLeftHalf)

method isPressed(display: LuckyDisplay): bool =
  display.passLuck
  display.hasLooked = true
  display.noted(display.shown.isPressed)

method waitForRelease(display: LuckyDisplay) = display.shown.waitForRelease

method askForKey(display: LuckyDisplay; typed: string): TypedKey =
  display.noted(display.shown.askForKey(typed))

method addNote(display: LuckyDisplay; page: Page; area: Area) = display.shown.addNote(page, area)

method pressedKey(display: LuckyDisplay): Option[char] =
  display.passLuck
  result = display.shown.pressedKey
  display.log.note(result.map(proc (key: char): int = ord(key)))

method finish(display: LuckyDisplay) = display.shown.finish

method ask(display: LuckyDisplay; ignored: Option[int]): int =
  display.passLuck
  display.noted(some(display.shown.ask(ignored))).get

method askFor(display: LuckyDisplay; patience: Option[Duration]): Option[int] =
  display.passLuck
  display.noted(display.shown.askFor(patience))

method look(display: LuckyDisplay): Option[int] =
  display.passLuck
  display.noted(display.shown.look)

method askWhereDropped(display: LuckyDisplay; ranges: DragRanges): Option[int] =
  ## While something is dragged the original draws random numbers, whatever for.
  result = display.shown.askWhereDropped(ranges)
  display.log.note(result)
  display.takeLuck

method isDraggable(display: LuckyDisplay; number: int): bool =
  display.noted(display.shown.isDraggable(number))

method time(display: LuckyDisplay): Duration =
  ## During a wait, somebody looks for a click before each look at the time.
  display.passLuck
  if display.turnsBackClock and not display.hasLooked: display.screen.clock.turnBack
  display.hasLooked = false
  result = display.shown.time
  display.log.noteTime(result)

method letPass(display: LuckyDisplay; time: Duration) =
  display.passLuck
  display.shown.letPass(time)

method showPhoto(display: LuckyDisplay; photo: Photo; longest: Duration) =
  display.shown.showPhoto(photo, longest)

method address(display: LuckyDisplay; message: Message; answers: Answers): Letter =
  (display.lastTitle, display.lastText) = (message.title, message.text)
  display.titles.inc message.title
  if display.desk != nil: display.desk.address(message, answers)
  else: display.shown.address(message, answers)

method isTold(display: LuckyDisplay; message: Message): bool =
  display.noted(display.shown.isTold(message))
