## Saved games and the best managers before anybody has played: the port's answers are those that
## the original's files give.

import host/[best_managers, original_shelf]
import mode/game_shelf
import offices/[own_autosave, own_shelf]
import sim/manager_tables
import suites
import world/[game_store, worlds]
from player import close, computer, gameFolder, newFolder, newPlayer, perform, start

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

suite "the shelf of the port, at first":
  test "has free places and the best managers at first, as the original's":
    let store = newGameStore(newFolder())
    let shelf = World(random: Random(state: 11)).newShelf(store, gameFolder, newAutosave(""))
    shelf.beginStart
    shelf.readShared
    let (slots, best) = askOriginal()
    check shelf.readSlots == slots
    check store.bestManagers == best
    check best[0].name == "Dobs"
