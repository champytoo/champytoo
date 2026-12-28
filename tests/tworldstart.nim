## The way from the start of the program to a game, in a world and in the original.

import std/[options, os]
import app/keyboard
import host/[computer, disk, hosted_world, input, live_random, processor, slot_storage]
import creations, differences, forgotten, known_runs, lone_days, mended_slips, new_worlds, pairs,
    player, states, suites, world_days
import io/stored_values
import play/[doors, shown_world]
import play/matches/kept_bugs
import play/menus/[autosave, game_shelf, menus, new_game, start]
import original_saves/[addresses, original_memory]
import sim/games except Player
import ui/[letters, start_menu]
import world/game_store
import world/worlds except Player

const
  startAt = 0x44C94'u32
  printOnConsole = 0xBE168'u32
  (logosBegin, logosEnd) = (0x44D2A'u32, 0x44D98'u32)
  originalsFolder = "C:\\" ## as the original calls it
  slotFiles = ["gndata", "pldata"] ## two of those that a saved game has
  slot = 5
  tooManyLeagues = [0, 1, 2, 3]
  neighbours = [[0, 5, 1], [1, 3, 4], [4, 2, 6], [6, 8, 7]] ## in the title of a game

type Start = object
  days: WorldDays
  menus: Menus
  shelf: GameShelf
  saved: array[2, ref bool] ## whether the game is one that was saved, as each of them says

template inOriginalsFolder(action: untyped) =
  ## Let the files of the game be in a folder that has the name which the original shows.
  let (before, folder) = (getCurrentDir(), newFolder())
  createSymlink(gameFolder, folder / originalsFolder)
  setCurrentDir(folder)
  try: action
  finally: setCurrentDir(before)

proc newStart(luck = 7'u32): Start =
  ## Both before the first page. What the original prints on the console nobody sees, and the port
  ## has no logos.
  let random = Random(state: luck)
  let days = newWorldDays(starting.makePath, proc (memory: OriginalMemory) =
    memory.writeRandom(random), created = World(random: random))
  if not isAlone():
    days.hosted.onReaching(printOnConsole, proc (computer: Computer) = computer.returnFromRoutine)
    days.hosted.onReaching(logosBegin, proc (computer: Computer) =
      computer.processor[eip] = logosEnd.listed)
    days.hosted.mendSlips
  let menus = days.world.newMenus(newGameStore(newFolder()), days.display, days.newPhotoDoors)
  menus.writesWrongPlaces = true
  let shelf = days.world.newShelf(menus.store, originalsFolder, newAutosave(""),
                                 kept = {Bug.low .. Bug.high})
  shelf.additions = {}
  days.display.game = days.world.newShownWorld(newDoors())
  Start(days: days, menus: menus, shelf: shelf, saved: [new bool, new bool])

proc walk(start: Start; go: proc (pages: Pair)) =
  ## Go from the first menu to a game.
  let rules = NewGameRules(warnsOfSpace: true, runsTitleTogether: true)
  inOriginalsFolder:
    start.days.walkStep("the start",
      hosted = proc () =
        start.saved[0][] = (start.days.hosted.call(startAt, {eax: 0}) and 0xFF) != 0,
      own = proc () = start.saved[1][] = start.menus.showStart(start.shelf, rules),
      walk = proc (pages: Pair) =
        pages.setForgotten
        go(pages))

proc press(pages: Pair; item: StartItem; where: string) = pages.press(startTargets[item], where)

proc enter(pages: Pair; text, where: string) =
  discard pages.act(where, proc (player: Player) = player.typeText(text))

proc escape(pages: Pair; where: string) =
  discard pages.act(where, proc (player: Player) =
    player.computer.input.pressKey(uint16(escapeKey))
    player.wait)

proc finish(pages: Pair; number: int) =
  if pages.press(number, "the end").isNone: raise newException(Mismatch, "there is no game yet")

proc fill(start: Start; slots: openArray[int]) =
  ## Have something in these slots.
  let world = restore(mainMenu).readWorld
  for slot in slots:
    start.menus.store.put(slot, "Unused Game #" & $slot, world)
    if isAlone(): continue
    for file in slotFiles:
      start.days.hosted.disk.replaceWritten(file & $slot & ".s16", "a game")

proc saveGame(start: Start) =
  ## Have a whole game in one slot.
  let saved = restore(mainMenu)
  saved.computer.saveSlot(1) # so that the files are as new as the memory
  if not isAlone(): start.days.hosted.putGame(saved.computer, slot)
  let world = saved.readWorld
  world.game.offeredClub = none(ClubId) # which the files do not have
  start.menus.store.put(slot, "Unused Game #" & $slot, world)

func forgetUnsaved(hosted, own: World) =
  ## The original does not keep its random numbers in a saved game. In the port nobody has offered
  ## the player a team then.
  hosted.random = own.random
  hosted.game.offeredClub = none(ClubId)

proc compare(start: Start; isSaved: bool) =
  ## Are both games the same, and do both say whether it was saved?
  let own = start.days.world
  own.putInOrder
  note(toStored(own[]))
  for each in start.saved[ord(isAlone()) .. 1]:
    if each[] != isSaved: raise newException(Mismatch, "one of them says that it was saved, or not")
  if isAlone(): return
  let memory = start.days.hosted.memory
  if isSaved: memory.exchangeClubNames
  else:
    memory.forgetUnread(own)
    own.takeNameOrder(memory)
  let hosted = start.days.hosted.readWorld
  hosted.plan = own.plan # What comes next is only decided after this.
  if isSaved: hosted.forgetUnsaved(own)
  hosted.putInOrder
  let difference = findDifference(hosted, own)
  if difference != "": raise newException(Mismatch, "the game" & difference)

suite "the start of the program in a world":
  comparedTest "leads to a new game":
    let start = newStart()
    start.walk(proc (pages: Pair) =
      pages.press(newGameItem, "leagues")
      for number in [0, 2, 0, 1, 8]: pages.press(number, "league " & $number)
      pages.press(doneControl, "slots")
      pages.press(3, "name")
      pages.enter("!", "teams")
      pages.press(3, "a team")
      pages.press(yesTarget, "first name")
      pages.enter("Fennel", "second name")
      pages.enter("Porter", "more teams")
      pages.finish(doneControl))
    start.compare(isSaved = false)
    check start.menus.store.nameOf(3) == "Saved Game #3!"
    start.days.close

  comparedTest "leads everywhere and back without a saved game":
    let start = newStart()
    start.walk(proc (pages: Pair) =
      pages.press(bestManagersItem, "hall of fame")
      pages.press(doneControl, "hall of fame, done")
      for item in [restoreItem, deleteItem]:
        pages.press(item, "no saved games")
        pages.press(doneControl, "no saved games, done")
      pages.press(changeFolderItem, "folder")
      pages.escape("the same folder")
      pages.press(newGameItem, "leagues")
      pages.press(doneControl, "too few leagues")
      pages.press(doneControl, "too few leagues, done")
      pages.press(newGameItem, "leagues")
      for number in tooManyLeagues: pages.press(number, "league " & $number)
      pages.press(doneControl, "too many leagues")
      pages.press(doneControl, "too many leagues, done")
      for leagues in neighbours:
        pages.press(newGameItem, "leagues")
        for number in leagues: pages.press(number, "league " & $number)
        pages.press(doneControl, "slots for " & $leagues)
        pages.press(doneControl, "slots, cancel")
      pages.press(newGameItem, "leagues")
      for number in [4, 6, 7, doneControl]: pages.press(number, "slots")
      pages.press(1, "name")
      pages.escape("no name")
      pages.press(doneControl, "leaving the leagues"))
    start.days.close

  comparedTest "loads and deletes saved games":
    let start = newStart()
    start.fill([2])
    start.saveGame
    start.walk(proc (pages: Pair) =
      pages.press(newGameItem, "leagues")
      for number in [1, doneControl, slot]: pages.press(number, "a slot in use")
      pages.press(noTarget, "keeping the old game")
      pages.press(doneControl, "the wrong message")
      pages.press(doneControl, "no leagues")
      pages.press(doneControl, "no leagues, done")
      pages.press(deleteItem, "which to delete")
      pages.press(doneControl, "none")
      for number in [startTargets[deleteItem], 2, noTarget]: pages.press(number, "not deleting")
      for number in [startTargets[deleteItem], 2, yesTarget]: pages.press(number, "deleting")
      for number in [startTargets[deleteItem], noTarget]: pages.press(number, "a single one")
      pages.finish(startTargets[restoreItem]))
    start.compare(isSaved = true)
    start.days.close
