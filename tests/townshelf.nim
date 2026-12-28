## Saved and new games without the original: the answers are those that the original's files give.

import std/[options, os]
import host/[best_managers, original_shelf]
import mode/game_shelf
import offices/[own_autosave, own_shelf]
import sim/manager_tables
import differences, suites
import world/[creation, game_store, worlds]
from player import close, computer, gameFolder, newFolder, newPlayer, perform, start

const leagues = {england}

type Setting = object
  world: World
  store: GameStore
  shelf: GameShelf

proc newSetting(folder = newFolder()): Setting =
  result = Setting(world: World(random: Random(state: 11)), store: newGameStore(folder))
  result.shelf = result.world.newShelf(result.store, gameFolder, newAutosave(""))
  result.shelf.beginStart
  result.shelf.readShared

proc beginGame(setting: Setting; slot: SlotNumber; name: string) =
  ## As the pages do it.
  let shelf = setting.shelf
  shelf.keepLeagues(leagues)
  shelf.choose(some(slot))
  shelf.nameSlot(slot, name)
  shelf.beginLoading(isNew = true)
  for step in LoadingStep: shelf.load(slot, step)
  shelf.endStart

func listUsed(slots: Slots): seq[int] =
  result = @[]
  for number, slot in slots:
    if slot.isUsed: result.add number

proc askOriginal(): tuple[slots: Slots, best: seq[BestManager]] =
  ## What the original's files say when nobody has played yet.
  let (player, slots) = (newPlayer(), new Slots)
  player.start
  let shelf = player.computer.newShelf(keptBugs = {})
  player.perform(proc () =
    shelf.readShared
    slots[] = shelf.readSlots)
  result = (slots[], player.computer.memory.readBestManagers)
  player.close

suite "the shelf of the port":
  test "has free places and the best managers at first, as the original's":
    let own = newSetting()
    let (slots, best) = askOriginal()
    check own.shelf.readSlots == slots
    check own.store.bestManagers == best
  test "keeps a game and what it is called":
    let folder = newFolder()
    let one = newSetting(folder)
    one.beginGame(3, "Up the Gunners")
    check one.shelf.readSlots.listUsed.len == 0
    one.store.save(one.world)
    let other = newSetting(folder)
    check other.shelf.readSlots.listUsed == @[3]
    check other.shelf.readSlots[3].name == "Up the Gunners"
    other.shelf.beginLoading(isNew = false)
    other.shelf.restore(3)
    check findDifference(one.world, other.world) == ""
    other.shelf.delete(3)
    check other.shelf.readSlots[3] == Slot(name: "Unused Game #3")
    check newSetting(folder).shelf.readSlots.listUsed.len == 0
  test "makes the game that the leagues and the luck give":
    let setting = newSetting()
    setting.beginGame(1, "A game")
    let world = create(NewWorld(leagues: leagues, random: Random(state: 11),
                                readOfficial: openOfficial(gameFolder)))
    check findDifference(setting.world, world) == ""
    check not setting.world.game.isBeingSetUp
  test "shows a damaged game, and says why it cannot be opened":
    let folder = newFolder()
    writeFile(folder / "game-2.save", "nonsense")
    let shelf = newSetting(folder).shelf
    check shelf.readSlots[2] == Slot(name: "Damaged Game #2", isUsed: true)
    expect SavedGameError: shelf.restore(2)
  test "keeps the best managers of all games":
    let folder = newFolder()
    let store = newSetting(folder).store
    store.bestManagers[0] = BestManager(name: "Somebody New", club: "Leyton Orient", points: 9999)
    store.saveHall
    check newSetting(folder).store.bestManagers == store.bestManagers
    writeFile(folder / "hall-of-fame", "nonsense")
    check newSetting(folder).store.bestManagers[0].name == "Dobs"
