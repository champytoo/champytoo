## A step of a day, done by the hosted game and by a world in the same state.
##
## Both show their pages in a computer of their own, so that those can be compared too. The second
## computer is nothing but a screen: all else is in the world.

import std/[algorithm, monotimes, options, sequtils, tables, times]
import host/[computer, guest_memory, hosted_world, layout, live_draws, live_game,
             original_competition_office, player_bridge, processor, sentences, squad_bridge,
             stand_ins]
import lucky_display, pairs, states
import mode/competition_office except Player
import offices/doors
import ui/[display, page]
import world/differences
import world/worlds except Player
from cup_days import setToday
from eventful_days import setDay
from match_days import clearUnknowns
from player import Player, close, computer, doneControl, has, perform, press
from walks import walkOn

type
  WorldDays* = ref object
    pages: Pair
    world*: World
    display*: Display ## where the world shows its pages
    timeInWorld*: Duration ## without the pages

const
  mostPages = 2000
  restartRandomAt = 0x1E358'u32
  (notesAt, keptNotesAt, notesSize) = (0x162'u32, 0x164'u32, 2) ## of a player: is he available?
  mostSteps = 400 ## of a walk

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
  WorldDays(pages: pages, world: world, display: screen.newLuckyDisplay(world))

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

proc newPhotoDoors*(days: WorldDays): Doors =
  ## Doors that lead nowhere yet, but the world's photos are behind its pages. The original never
  ## finds the photo of a cup whose name fills all of its place in the record.
  const longestPhoto = 12
  let elsewhere = days.screen.newCompetitionOffice
  let world = days.world
  func isLost(file: string): bool =
    file.len == longestPhoto and world.campaigns.items.anyIt(it.photo == file)
  result = newDoors()
  result.showPhoto = proc (files: seq[string]) =
    if not files[0].isLost: elsewhere.choosePhoto(Photo(file: files[0]))

proc vary*(days: WorldDays; change: proc (memory: GuestMemory)) =
  ## Change the same in both.
  for player in [days.pages.original, days.pages.port]: change(player.computer.memory)
  days.world[] = days.hosted.readWorld[]

proc goTo*(days: WorldDays; day: int) =
  ## Go to another day of the same month.
  for player in [days.pages.original, days.pages.port]: player.computer.memory.setDay(day)
  days.world.game.today.get.day = day
  days.world.game.weekday = days.world.game.today.get.weekday

proc prepareMatches*(days: WorldDays) =
  ## Let the original know what the port takes for what it does not know. Luck is not to begin anew
  ## by the time of day whenever it makes up a player.
  days.pages.clearUnknowns
  days.hosted.onReaching(restartRandomAt, proc (computer: Computer) = computer.returnFromRoutine)

proc prepareNotes*(days: WorldDays) =
  ## Let the original find what it noted about players before their last match as it is now.
  let memory = days.hosted.memory
  for number in 0 ..< memory.countPlayers:
    let start = PlayerId(number).placeOf.address
    memory.writeBytes(start + keptNotesAt, memory.readBytes(start + notesAt, notesSize))

proc goTo*(days: WorldDays; date: Date) =
  for player in [days.pages.original, days.pages.port]:
    player.computer.memory.setToday(date)
    player.computer.memory.setDay(date.day) # and the weekday
  days.world.game.today = some(date)
  days.world.game.weekday = date.weekday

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

proc shareSpellings(hosted, own: World) =
  ## The original writes a name into a report as whoever had it first, with or without capitals, and
  ## then does not know its owner again.
  for number in 0 ..< min(hosted.reports.len, own.reports.len):
    for side, names in hosted.reports[number].names.mpairs:
      for shirt, name in names.mpairs:
        let other {.cursor.} = own.reports[number].names[side][shirt]
        if (name.firstName, name.secondName) != (other.firstName, other.secondName) and
            name.firstName.toCapitals == other.firstName.toCapitals and
            name.secondName.toCapitals == other.secondName.toCapitals:
          name = other

proc sortGuests(world: World) =
  ## The original does not know which team was filled up first.
  world.filledTeams.sort(proc (one, other: ClubId): int = cmp(int(one), int(other)))
  world.guests.sort(proc (one, other: Guest): int = cmp(int(one.id), int(other.id)))

proc noteFirstLosers(days: WorldDays; hosted: World) =
  ## Until the first semi-finals ever the original remembers nobody who has lost a match.
  for name in [worldCup, europeanChampionship]:
    let id = hosted.game.famous[name]
    if days.hosted.memory.readLosers(id)[0] == ClubId(0):
      hosted.campaigns[id].losers = days.world.campaigns[id].losers

proc findDifference*(days: WorldDays): string =
  ## What is not the same in the two games now. The first is that of the hosted game.
  let hosted = days.hosted.readWorld
  forgetOldContracts(hosted.deals, days.world.deals)
  shareSpellings(hosted, days.world)
  days.noteFirstLosers(hosted)
  for world in [hosted, days.world]:
    world.shareNumbers
    world.sortGuests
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
