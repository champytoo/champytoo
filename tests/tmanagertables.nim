## The tables of managers and the hall of fame against the original's.

import std/[options, os]
import host/[computer, controls, live_game, menus_bridge]
import original_saves/[addresses, original_memory]
import sim/games except Player
import pairs, player, states, suites

const
  (reputations, points, jobs, hallOfFame) = (0, 1, 2, 7) ## in the menu of managers
  (previous, next) = (0, 1)
  (firstManager, firstClub) = (10, 22)
  isMenuOpenAt = 0xA44966'u32.listed
  settingUpAt = 0xA44965'u32.listed
  pagesToSee = 8 ## as many as the table of jobs has here
  allPages = 34
  clubTable = 0x585260'u32.listed
  clubSize = 0x5BA'u32
  contentAt = [0x2C'u32, 0x2E, 0x30] ## how content the board was, and is
  edges = [74, 75, 124, 125, 149, 150, 174, 175] ## of the words for reputations

proc openMenu(memory: OriginalMemory) =
  ## The snapshots are from inside of the front menu, and nobody waits for the pages.
  memory.write(isMenuOpenAt, 0'u8)
  memory.write(settingUpAt, 1'u8)

proc givePoints(memory: OriginalMemory) =
  ## Let some have points, two of them as many, and some lead a country and a club.
  memory.openMenu
  let game = memory.readGame
  for id, manager in game.managers:
    var changed = manager
    if int(id) mod 7 == 3: changed.points = int(id) mod 90 - 20
    if manager.human.isSome: changed.points = 30000 * (int(manager.human.get) + 9)
    if int(id) mod 5 == 1 and manager.club.isSome:
      changed.nationalTeam = game.clubs[manager.club.get].nation
    if changed != manager: memory.writeManager(id, changed)

proc unsettle(memory: OriginalMemory) =
  ## Let the boards be content or not, some clubs be second teams, and reputations be all kinds.
  memory.openMenu
  let game = memory.readGame
  for id, club in game.clubs:
    var changed = club
    if int(id) mod 11 == 2: changed.isReserveTeam = true
    if int(id) mod 13 == 5: changed.isUnder21 = true
    memory.writeClub(id, changed)
    let isHuman = club.manager.isSome and game.managers[club.manager.get].human.isSome
    let content = if isHuman: 2990'i16 # so that they are not on the first page
                  else: [1000'i16, 1500, 2999, 3000][int(id) mod 4]
    for place in contentAt:
      memory.write(clubTable + uint32(id) * clubSize + place, content)
  for id, manager in game.managers:
    var changed = manager
    changed.reputation = edges[int(id) mod edges.len]
    if manager.human.isNone: memory.writeManager(id, changed)

proc newMenuPair[T: State | string](snapshot: T; prepare: proc (memory: OriginalMemory)): Pair =
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true
  result.begin(managersAt, noRegisters, "managers")

proc turnPages(pair: Pair; item: int; where: string; back = pagesToSee) =
  ## Turn the pages of a table a few times forward and then back, past both ends of a short one.
  pair.press(item, where)
  if not pair.original.has(next): # there is only a message
    pair.press(doneControl, where & ", done")
    return
  for (direction, count) in [(next, pagesToSee), (previous, back)]:
    for step in 1 .. count:
      pair.press(direction, where & ", " & $direction & " for time " & $step)
  pair.press(doneControl, where & ", done")

suite "the tables of managers":
  test "are the original's":
    for snapshot in [mainMenu.makePath, severalManagers.makePath, seasonFolder / "1998-01",
                     seasonFolder / "1998-06"]:
      let pair = newMenuPair(snapshot, openMenu)
      for item in [reputations, points, jobs]: pair.turnPages(item, snapshot & ", " & $item)
      require pair.press(doneControl, "leaving").isSome
      pair.compareEverything

  test "lead to managers and clubs":
    let pair = newMenuPair(mainMenu, openMenu)
    for item in [reputations, jobs]:
      pair.press(item, "table " & $item)
      for first in [firstManager, firstClub]:
        var number = first
        while not pair.original.has(number): inc number # not each row has both
        pair.press(number, "to number " & $number)
        pair.press(doneControl, "back from number " & $number)
      pair.press(doneControl, "table, done")
    pair.compareEverything

  test "are the original's when many have points":
    let pair = newMenuPair(severalManagers, givePoints)
    for item in [reputations, points, jobs]: pair.turnPages(item, "table " & $item)
    pair.press(points, "points")
    check pair.port.computer.memory.readControls.len > 3
    pair.press(doneControl, "points, done")
    pair.compareEverything

  test "are the original's for all kinds of reputations and boards":
    let pair = newMenuPair(severalManagers, unsettle)
    for item in [reputations, jobs]:
      pair.turnPages(item, "table " & $item, back = allPages)
    pair.compareEverything

suite "the hall of fame":
  test "has the people who play in their places":
    let pair = newMenuPair(severalManagers, givePoints)
    pair.press(hallOfFame, "hall of fame")
    pair.press(doneControl, "hall of fame, done")
    pair.compareEverything
