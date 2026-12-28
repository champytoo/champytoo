## A step of a day, done by the original alone, or by the hosted game, and by a world in the same
## state.
##
## Both show their pages in a computer of their own, so that those can be compared too. The second
## computer is nothing but a screen: all else is in the world.

import std/[monotimes, options, sequtils, tables, times]
import host/[arranging_bridge, computer, disk, hosted_world, live_game, manager_career_bridge,
             new_players_bridge, photos, player_bridge, processor, squad_bridge, stand_ins]
import io/texts
import differences, display_logs, lone_days, lucky_display, original_alone, pairs, states
import mode/competition_office except Player
import offices/doors
import original_saves/[addresses, draw_reader, original_memory]
import ui/display
import world/[guests, player_facts]
import world/worlds except Player
from cup_days import setToday
from eventful_days import setDay
from invented/invented_game import isInvented
from player import Player, close, computer, doneControl, gameFolder, has, perform, press
from walks import walkOn

type
  WorldDays* = ref object
    pages: Pair
    world*: World
    display*: LuckyDisplay ## where the world shows its pages
    timeInWorld*: Duration ## without the pages

const
  mostPages = 2000
  (notesAt, keptNotesAt, notesSize) = (0x162'u32, 0x164'u32, 2) ## of a player: is he available?
  mostSteps = 400 ## of a walk

proc newWorldDays*(path: string; prepare: proc (memory: OriginalMemory) = nil;
                   created: World = nil; hosted = originalOnly): WorldDays =
  ## Both in the state of a snapshot, which `prepare` may change. The world is read from there too,
  ## if there is none that was `created` in the same state. The `hosted` game is the original alone,
  ## as a mistake in what both take from the port would not show.
  let pages = Pair(original: restoreFrom(path, hosted),
                   port: restoreFrom(path, portToCompare))
  if prepare != nil:
    for player in [pages.original, pages.port]: prepare(player.computer.memory)
  pages.prepareOriginal
  if gameFolder.isInvented: pages.original.computer.chooseHostGrounds
  let screen = pages.port.computer
  let world = if created == nil: screen.readWorld else: created
  WorldDays(pages: pages, world: world, display: screen.newLuckyDisplay(world))

proc openBy*(days: WorldDays; doors: Doors) =
  ## Let a click on a name in the world open its page through these doors.
  let screen = days.pages.port.computer
  screen.standInFor(showSquadAt, proc (computer: Computer; registers: Registers) =
    days.display.log.note(teamOpened, registers.readShort(eax))
    doors.openSquad(ClubId(registers.readShort(eax))))
  screen.standInFor(showPlayerAt, proc (computer: Computer; registers: Registers) =
    days.display.log.note(playerOpened, registers.readShort(eax))
    doors.openPlayer(PlayerId(registers.readShort(eax))))
  screen.standInFor(showCareerAt, proc (computer: Computer; registers: Registers) =
    days.display.log.note(managerOpened, registers.readShort(eax))
    doors.openManager(ManagerId(registers.readShort(eax))))

proc close*(days: WorldDays) = days.pages.close

proc save*(days: WorldDays; path: string) = days.pages.original.save(path)
  ## Keep the hosted game.

proc hosted*(days: WorldDays): Computer = days.pages.original.computer

proc screen*(days: WorldDays): Computer = days.pages.port.computer
  ## Where the world shows its pages.

proc newPhotoDoors*(days: WorldDays): Doors =
  ## Doors that lead nowhere yet, but the world's photos are behind its pages. The original never
  ## finds the photo of a cup whose name fills all of its place in the record, and does not show the
  ## ground behind the report of a match that somebody wants to read because of their players.
  const longestPhoto = 12
  let world = days.world
  func isLost(file: string): bool =
    file.len == longestPhoto and world.campaigns.items.anyIt(it.photo == file)
  proc isThere(file: string): bool =
    not file.isLost and days.screen.disk.findPath(file.encode).isSome
  let memory = days.screen.memory
  proc show(files: seq[string]) =
    let found = files.filterIt(it.isThere)
    if found.len > 0: memory.bringBack(KeptPhoto(found[0].encode))
  result = newDoors()
  result.showPhoto = show
  result.showOnPhoto = proc (files: seq[string]; page: ShowPage) =
    let before = memory.keepPhoto
    if days.world.current.match.showing != onlyReport: show(files)
    page()
    memory.bringBack(before)
  result.playOnPhoto = result.showOnPhoto

proc vary*(days: WorldDays; change: proc (memory: OriginalMemory)) =
  ## Change the same in both.
  for player in [days.pages.original, days.pages.port]: change(player.computer.memory)
  days.world[] = days.hosted.readWorld[]

proc goTo*(days: WorldDays; day: int) =
  ## Go to another day of the same month.
  for player in [days.pages.original, days.pages.port]: player.computer.memory.setDay(day)
  days.world.game.today.get.day = day
  days.world.game.weekday = days.world.game.today.get.weekday

proc sendGuestsAway*(days: WorldDays) =
  ## The original keeps those of a match that could not be held until the main menu opens.
  for club in days.hosted.memory.listClubsWithMadeUp: days.hosted.sendGuestsAway(club)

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

func isNamesake(world: World; name: ReportedName): bool =
  ## Is there somebody else by now with the number and the name of a player in a report, who has
  ## left? The original takes him for the same one.
  if name.player.isNone or world.isForgotten(name.player.get): return false
  let player = world.readPlayer(name.player.get)
  (player.firstName, player.secondName) == (name.firstName, name.secondName)

template shareSpelling(hosted, own: untyped) =
  ## Both are a name, if they are the same but for capitals.
  if (hosted.firstName, hosted.secondName) != (own.firstName, own.secondName) and
      hosted.firstName.toCapitals == own.firstName.toCapitals and
      hosted.secondName.toCapitals == own.secondName.toCapitals:
    (hosted.firstName, hosted.secondName) = (own.firstName, own.secondName)

proc shareSpellings(hosted, own: World) =
  ## The original writes a name into a report, or into the notes about a manager, as whoever had it
  ## first, with or without capitals. In a report it then does not know its owner again.
  for id, notes in hosted.managerNotes.items.mpairs:
    for number in 0 ..< min(notes.len, own.managerNotes.items[id].len):
      shareSpelling(notes[number].deal, own.managerNotes.items[id][number].deal)
  for number in 0 ..< min(hosted.reports.len, own.reports.len):
    for side, names in hosted.reports[number].names.mpairs:
      for shirt, name in names.mpairs:
        let other {.cursor.} = own.reports[number].names[side][shirt]
        if (name.firstName, name.secondName) != (other.firstName, other.secondName) and
            name.firstName.toCapitals == other.firstName.toCapitals and
            name.secondName.toCapitals == other.secondName.toCapitals:
          name = other
        elif other.player.isNone and own.isNamesake(name):
          name.player = none(PlayerId)

func keepAsOriginal(incidents: seq[Incident]): seq[Incident] =
  ## The original has room for 40. After that it goes on with the second one again.
  const room = 40
  result = @[]
  for incident in incidents:
    if result.len == room: result.setLen(1)
    result.add incident

proc shareIncidents(hosted, own: World) =
  ## The port keeps all of a match with a very long shootout.
  for number in 0 ..< min(hosted.reports.len, own.reports.len):
    template incidents(world: World): untyped = world.reports[number].match.incidents
    if hosted.incidents == own.incidents.keepAsOriginal: hosted.incidents = own.incidents

proc shareUnplannedRounds(hosted, own: World) =
  ## The original alone does not note where the rounds of a new competition end, nor that young
  ## countries have one when their first match is arranged. Nobody has planned those, so they have
  ## no date.
  for id in own.game.competitions.ids:
    template rounds(world: World): untyped = world.game.competitions[id].rounds
    let common = min(hosted.rounds.len, own.rounds.len)
    let others = hosted.rounds[common .. ^1] & own.rounds[common .. ^1]
    if others.allIt(it.date.isNone):
      hosted.rounds = hosted.rounds[0 ..< common] & own.rounds[common .. ^1]

proc shareUnusedFlags(hosted, own: World) =
  ## Nothing reads whether somebody has extended his contract, or what a guest was in the team once
  ## he is gone. The original can leave there what it has never set, or what an earlier guest was.
  for id, player in hosted.game.players.items.mpairs:
    if id < own.game.players.len: player.hasExtended = own.game.players.items[id].hasExtended
  for guest in hosted.formerGuests.mitems:
    if own.isForgotten(guest.id): continue
    let same = own.findGuest(guest.id).player
    guest.player.hasExtended = same.hasExtended
    guest.player.isUnavailable = same.isUnavailable
    guest.player.matchShirt = same.matchShirt

proc noteFirstLosers(days: WorldDays; hosted: World) =
  ## Until the first semi-finals ever the original remembers nobody who has lost a match.
  for name in [worldCup, europeanChampionship]:
    let id = hosted.game.famous[name]
    if days.hosted.memory.readLosers(id)[0] == ClubId(0):
      hosted.campaigns[id].losers = days.world.campaigns[id].losers

proc findDifference*(days: WorldDays): string =
  ## What is not the same in the two games now. The first is that of the hosted game.
  let hosted = days.hosted.readWorld
  let waitsForPlayer = hosted.plan.waitsForPlayer
  hosted.plan = days.world.plan # The original has most of it where no snapshot tells.
  hosted.plan.waitsForPlayer = waitsForPlayer
  forgetOldContracts(hosted.deals, days.world.deals)
  shareSpellings(hosted, days.world)
  shareIncidents(hosted, days.world)
  shareUnplannedRounds(hosted, days.world)
  shareUnusedFlags(hosted, days.world)
  days.noteFirstLosers(hosted)
  for world in [hosted, days.world]: world.putInOrder
  findDifference(hosted, days.world)

proc compareWorlds*(days: WorldDays; where: string) =
  ## Fail if the games are not the same.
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

proc beginStep(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.}): Answer =
  ## Let both do a step, up to where it waits or is over.
  let first = days.pages.original
  days.pages.act(where, proc (player: Player) =
    if player == first:
      player.begin(hosted)
    else:
      let start = getMonoTime()
      player.begin(own)
      days.timeInWorld += getMonoTime() - start)

proc walkStep*(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.};
               walk: proc (pages: Pair)) =
  ## Let both do a step, with somebody who answers in their own way.
  if days.beginStep(where, hosted, own).isNone: walk(days.pages)

proc doStep*(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.};
             seed = none(int)): int {.discardable.} =
  ## Let both do a step, and compare each page. News is read, and questions are answered in turn
  ## with yes and no, or if there is a seed, by chance. Returns how many pages there were, if they
  ## were not left to chance.
  let first = days.pages.original
  var answer = days.beginStep(where, hosted, own)
  if answer.isNone and seed.isSome:
    days.pages.walkOn(seed.get, where, most = mostSteps)
    answer = first.answer[]
  result = 0
  while answer.isNone and result < mostPages:
    inc result
    answer = days.pages.press((if first.has(doneControl): doneControl else: result mod 2),
                              where & ", page " & $result)
  if answer.isNone: raise newException(Mismatch, where & ": too many pages")

proc compareStep*(days: WorldDays; where: string; hosted, own: proc () {.gcsafe.};
                  seed = none(int)): int {.discardable.} =
  ## Let both do a step, and compare the games too.
  result = days.doStep(where, hosted, own, seed)
  days.compareWorlds(where)

proc compareWalk*(days: WorldDays; where: string; listing: Address; own: proc () {.gcsafe.};
                  walk: proc (pages: Pair)) =
  ## The same with a routine of the hosted game, and somebody who answers in their own way.
  let computer = days.hosted
  days.walkStep(where, proc () = discard computer.call(listing, noRegisters), own, walk)
  days.compareWorlds(where)

proc compareStep*(days: WorldDays; where: string; listing: Address; own: proc () {.gcsafe.};
                  registers: seq[(Register, int)] = @[]; seed = none(int)): int {.discardable.} =
  ## The same with a routine of the hosted game.
  let computer = days.hosted
  days.compareStep(where, proc () = discard computer.call(listing, registers), own, seed)
