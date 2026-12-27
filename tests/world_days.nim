## A step of a day, done by the hosted game and by a world in the same state.
##
## Both show their pages in a computer of their own, so that those can be compared too. The second
## computer is nothing but a screen: all else is in the world.

import std/[monotimes, options, tables, times]
import host/[computer, guest_memory, layout, hosted_world, live_random, page_display,
             player_bridge, processor, sentences, squad_bridge, stand_ins]
import pairs, states
import ui/[display, letters, page]
import offices/doors
import world/differences
import world/worlds except Player
from eventful_days import setDay
from player import Player, close, computer, doneControl, has, perform, press
from walks import walkOn

type
  WorldDays* = ref object
    pages: Pair
    world*: World
    display*: Display ## where the world shows its pages
    timeInWorld*: Duration ## without the pages
  LuckyDisplay = ref object of Display
    ## Some pages choose a photo by chance, with the random numbers of the game.
    screen: Computer
    world: World
    shown: Display

const
  mostPages = 2000
  mostSteps = 400 ## of a walk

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

proc newWorldDays*(path: string; prepare: proc (memory: GuestMemory) = nil;
                   created: World = nil): WorldDays =
  ## Both in the state of a snapshot, which `prepare` may change. The world is read from there too,
  ## if there is none that was `created` in the same state.
  let pages = Pair(original: restoreFrom(path, portToCompare),
                   port: restoreFrom(path, portToCompare))
  if prepare != nil:
    for player in [pages.original, pages.port]: prepare(player.computer.memory)
  let screen = pages.port.computer
  let world = if created == nil: screen.readWorld else: created
  let shown = screen.newHostDisplay
  WorldDays(pages: pages, world: world,
            display: LuckyDisplay(screen: screen, world: world,
                                  shown: shown, lettering: shown.lettering))

proc openBy*(days: WorldDays; doors: Doors) =
  ## Let a click on a name in the world open its page through these doors.
  let screen = days.pages.port.computer
  screen.standInFor(showSquadAt, proc (computer: Computer; registers: Registers): int32 =
    doors.openSquad(ClubId(registers.readShort(eax))))
  screen.standInFor(showPlayerAt, proc (computer: Computer; registers: Registers): int32 =
    doors.openPlayer(PlayerId(registers.readShort(eax))))

proc close*(days: WorldDays) = days.pages.close

proc hosted*(days: WorldDays): Computer = days.pages.original.computer

proc screen*(days: WorldDays): Computer = days.pages.port.computer
  ## Where the world shows its pages.

proc vary*(days: WorldDays; change: proc (memory: GuestMemory)) =
  ## Change the same in both.
  for player in [days.pages.original, days.pages.port]: change(player.computer.memory)
  days.world[] = days.hosted.readWorld[]

proc goTo*(days: WorldDays; day: int) =
  ## Go to another day of the same month.
  for player in [days.pages.original, days.pages.port]: player.computer.memory.setDay(day)
  days.world.game.today.get.day = day
  days.world.game.weekday = days.world.game.today.get.weekday

proc begin(player: Player; work: proc () {.gcsafe.}) =
  let answer = new Answer
  player.answer = answer
  player.perform(proc () =
    work()
    answer[] = some(0'i32))

proc forgetOldContracts(hosted, own: var seq[Deal]) =
  ## The original's memory does not tell whether somebody was offered a contract yet, or whether
  ## one of an earlier deal is still there.
  for number in 0 ..< min(hosted.len, own.len):
    for place in 0 ..< min(hosted[number].bids.len, own[number].bids.len):
      template bid(deals: untyped): untyped = deals[number].bids[place]
      if own.bid.contract.isNone: hosted.bid.contract = none(Contract)
      for i in 0 ..< min(hosted.bid.exchanges.len, own.bid.exchanges.len):
        if own.bid.exchanges[i].contract.isNone: hosted.bid.exchanges[i].contract = none(Contract)

proc shareNumbers(world: World) =
  ## A name that people of several countries have is in the book for each of them. Which of these a
  ## record refers to makes no difference, and the original takes any.
  var first: Table[(NameHolder, string), int]
  var numbers: seq[int]
  for number, name in world.names.names:
    numbers.add first.mgetOrPut((name.holder, name.text.toCapitals), number)
  world.renumberNames(numbers)

proc findDifference*(days: WorldDays): string =
  ## What is not the same in the two games now. The first is that of the hosted game.
  let hosted = days.hosted.readWorld
  forgetOldContracts(hosted.deals, days.world.deals)
  for world in [hosted, days.world]: world.shareNumbers
  findDifference(hosted, days.world)

proc compareWorlds(days: WorldDays; where: string) =
  let difference = days.findDifference
  if difference != "": raise newException(Mismatch, where & difference)

proc comparePage*(days: WorldDays; where: string; listing: Address; own: proc () {.gcsafe.};
                  registers: seq[(Register, int)]; walk: proc (pages: Pair)) =
  ## Let both open a page, go through it, leave it, and compare the games.
  let (first, computer) = (days.pages.original, days.hosted)
  discard days.pages.act(where, proc (player: Player) =
    if player == first: player.begin(proc () = discard computer.call(listing, registers))
    else: player.begin(own))
  walk(days.pages)
  if days.pages.press(doneControl, where & ", leaving").isNone:
    raise newException(Mismatch, where & ": somebody is still there")
  days.compareWorlds(where)

proc compareStep*(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.};
                  seed = none(int)): int {.discardable.} =
  ## Let both do a step, compare each page and then the games. News is read, and questions are
  ## answered in turn with yes and no, or if there is a seed, by chance. Returns how many pages
  ## there were, if they were not left to chance.
  let first = days.pages.original
  var answer = days.pages.act(where, proc (player: Player) =
    if player == first:
      player.begin(hosted)
    else:
      let start = getMonoTime()
      player.begin(own)
      days.timeInWorld += getMonoTime() - start)
  if answer.isNone and seed.isSome:
    days.pages.walkOn(seed.get, where, most = mostSteps)
    answer = first.answer[]
  while answer.isNone and result < mostPages:
    inc result
    answer = days.pages.press((if first.has(doneControl): doneControl else: result mod 2),
                              where & ", page " & $result)
  if answer.isNone: raise newException(Mismatch, where & ": too many pages")
  days.compareWorlds(where)

proc compareStep*(days: WorldDays; where: string; listing: Address; own: proc () {.gcsafe.};
                  registers: seq[(Register, int)] = @[]; seed = none(int)): int {.discardable.} =
  ## The same with a routine of the hosted game.
  let computer = days.hosted
  days.compareStep(where, proc () = discard computer.call(listing, registers), own, seed)
