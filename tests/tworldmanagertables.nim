## The tables of managers and the hall of fame in a world, against the original's.

import std/[options, os]
import host/live_game
import known_runs, menu_days, pairs, player, states, suites
import play/managers/manager_menu
import original_saves/original_memory
import sim/games except Player
import ui/main_menu

const
  tables = [reputationsItem, pointsItem, jobNewsItem]
  (previousPage, nextPage) = (0, 1)
  (firstManager, firstClub) = (10, 22)
  pagesToSee = 8 ## as many as the table of jobs has here
  allPages = 34
  contentAt = [0x2C'u32, 0x2E, 0x30] ## in a club: how content the board was, and is
  edges = [74, 75, 124, 125, 149, 150, 174, 175] ## of the words for reputations

proc givePoints(memory: OriginalMemory) =
  ## Let some have points, two of them as many, and some lead a country and a club.
  memory.waitForPlayer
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
  memory.waitForPlayer
  let game = memory.readGame
  for id, club in game.clubs:
    var changed = club
    if int(id) mod 11 == 2: changed.isReserveTeam = true
    if int(id) mod 13 == 5: changed.isUnder21 = true
    memory.writeClub(id, changed)
    let isHuman = club.manager.isSome and game.managers[club.manager.get].human.isSome
    let content = if isHuman: 2990'i16 # so that they are not on the first page
                  else: [1000'i16, 1500, 2999, 3000][int(id) mod 4]
    for place in contentAt: memory.write(id.placeOf.address + place, content)
  for id, manager in game.managers:
    var changed = manager
    changed.reputation = edges[int(id) mod edges.len]
    if manager.human.isNone: memory.writeManager(id, changed)

proc turnPages(pages: Pair; item: ManagersItem; back = pagesToSee) =
  ## Turn the pages of a table a few times forward and then back, past both ends of a short one.
  pages.press(ord(item), $item)
  if not pages.port.has(nextPage): # there is only a message
    pages.press(doneControl, $item & ", done")
    return
  for (direction, count) in [(nextPage, pagesToSee), (previousPage, back)]:
    for step in 1 .. count: pages.press(direction, $item & ", " & $direction & " for time " & $step)
  pages.press(doneControl, $item & ", done")

proc visit(path: string; prepare: proc (memory: OriginalMemory); look: proc (pages: Pair)) =
  ## Go to the menu of managers, and do something there.
  let menus = newMenuDays(path, prepare)
  menus.walk(path, managersAt, showManagers, proc (pages: Pair) =
    look(pages)
    pages.pressLast(doneControl, "leaving"))
  menus.close

suite "the tables of managers of a world":
  comparedTest "are the original's":
    for path in [State.mainMenu.makePath, severalManagers.makePath, seasonFolder / "1998-01",
                 seasonFolder / "1998-06"]:
      visit(path, waitForPlayer, proc (pages: Pair) =
        for item in tables: pages.turnPages(item))

  comparedTest "lead to managers and clubs":
    visit(State.mainMenu.makePath, waitForPlayer, proc (pages: Pair) =
      for item in [reputationsItem, jobNewsItem]:
        pages.press(ord(item), $item)
        for first in [firstManager, firstClub]:
          var number = first
          while not pages.port.has(number): inc number # not each row has both
          pages.press(number, "to number " & $number)
          pages.press(doneControl, "back from number " & $number)
        pages.press(doneControl, $item & ", done"))

  comparedTest "are the original's when many have points":
    visit(severalManagers.makePath, givePoints, proc (pages: Pair) =
      for item in tables: pages.turnPages(item)
      pages.press(ord(pointsItem), "points")
      check pages.port.controlNumbers.len > 3
      pages.press(doneControl, "points, done"))

  comparedTest "are the original's for all kinds of reputations and boards":
    visit(severalManagers.makePath, unsettle, proc (pages: Pair) =
      for item in [reputationsItem, jobNewsItem]: pages.turnPages(item, back = allPages))

suite "the hall of fame of a world":
  comparedTest "has the people who play in their places":
    visit(severalManagers.makePath, givePoints, proc (pages: Pair) =
      pages.press(ord(hallOfFameItem), "hall of fame")
      pages.press(doneControl, "hall of fame, done"))
