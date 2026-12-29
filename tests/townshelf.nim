## Saved and new games without the original.
##
## Needs nothing of the original.

import std/[options, os]
import play/menus/game_shelf
import sim/managers/manager_tables
import differences, invented_worlds, suites
import world/[creation, game_store, worlds]
from folders import newFolder

const leagues = {england}

type Setting = object
  world: World
  store: GameStore
  shelf: GameShelf

proc newSetting(folder = newFolder()): Setting =
  result = Setting(world: World(random: Random(state: 11)), store: newGameStore(folder))
  result.shelf = result.world.newShelf(result.store, inventedFolder, newAutosave(""))
  result.shelf.beginStart
  result.shelf.readShared

proc beginGame(setting: Setting; slot: SlotNumber; name: string) =
  ## As the pages do it.
  let shelf = setting.shelf
  shelf.keepLeagues(leagues)
  shelf.store.slot = some(slot)
  shelf.store.name(slot, name)
  shelf.beginNew
  for step in LoadingStep: shelf.load(step)
  shelf.endStart

func listUsed(slots: Slots): seq[int] =
  result = @[]
  for number, slot in slots:
    if slot.isUsed: result.add number

suite "the shelf of the port":
  test "keeps a game and what it is called":
    let folder = newFolder()
    let one = newSetting(folder)
    one.beginGame(3, "Up the Gunners")
    check one.shelf.readSlots.listUsed.len == 0
    one.store.save(one.world)
    let other = newSetting(folder)
    check other.shelf.readSlots.listUsed == @[3]
    check other.shelf.readSlots[3].name == "Up the Gunners"
    other.shelf.restore(3)
    check findDifference(one.world, other.world) == ""
    other.store.delete(3)
    check other.shelf.readSlots[3] == Slot(name: "Unused Game #3")
    check newSetting(folder).shelf.readSlots.listUsed.len == 0
  test "makes the game that the leagues and the luck give":
    let setting = newSetting()
    setting.beginGame(1, "A game")
    let world = newInventedWorld(leagues, luck = Random(state: 11))
    check findDifference(setting.world, world) == ""
    check not setting.world.game.isBeingSetUp
  test "shows a damaged game, and says why it cannot be opened":
    let folder = newFolder()
    writeFile(folder / "game-2.save", "nonsense")
    let shelf = newSetting(folder).shelf
    check shelf.readSlots[2] == Slot(name: "Damaged Game #2", isUsed: true)
    expect SavedGameError: shelf.restore(2)
  test "shows a game that nobody may read, and says why it cannot be opened":
    let folder = newFolder()
    let path = folder / "game-2.save"
    writeFile(path, "a game")
    setFilePermissions(path, {})
    defer: setFilePermissions(path, {fpUserRead, fpUserWrite})
    let shelf = newSetting(folder).shelf
    check shelf.readSlots[2] == Slot(name: "Damaged Game #2", isUsed: true)
    expect SavedGameError: shelf.restore(2)
  test "keeps the best managers of all games":
    let folder = newFolder()
    let store = newSetting(folder).store
    check store.bestManagers[0].name != ""
    store.bestManagers[0] = BestManager(name: "Somebody New", club: "Leyton Orient", points: 9999)
    store.saveHall
    check newSetting(folder).store.bestManagers == store.bestManagers
    writeFile(folder / "hall-of-fame", "nonsense")
    check newSetting(folder).store.bestManagers == newSetting().store.bestManagers
