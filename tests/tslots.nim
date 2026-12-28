## Saved games of the original, as the port reads them into memory and as the original does.

import std/[options, os]
import host/[computer, original_shelf, processor, saving_bridge]
import mode/game_shelf
import original_saves/[addresses, original_memory]
import sim/games except Player
import sim/bugs
import creations, pairs, player, states, suites

const
  slot = 1
  restoration = [0x36804'u32, 0x36A20, 0x36DF8, 0x36F90, 0x370F8, 0x37238, 0x38294, 0x39B80,
                 0x3B0E4]
  loadCommentaryAt = 0x3C9AC'u32
  dearestFeeAt = 0xA433B7'u32
  months = ["1997-08", "1998-02", "1998-06"]

proc beginRestoring(shelf: GameShelf) =
  shelf.beginStart
  shelf.readShared
  shelf.choose(some(SlotNumber(slot)))
  shelf.beginLoading(isNew = false)

proc findDifferenceInRestoring(snapshot: string): string =
  ## Restore the same files in both ways, after a fresh start.
  let saved = restoreFrom(snapshot, originalOnly)
  let pair = newPair(starting)
  for player in [pair.original, pair.port]:
    player.putGame(saved, slot)
    let shelf = player.computer.newShelf(pageBugs)
    player.perform(proc () = shelf.beginRestoring)
  saved.close
  let shelf = pair.port.computer.newShelf(pageBugs)
  pair.port.perform(proc () = shelf.restore(SlotNumber(slot)))
  let computer = pair.original.computer
  pair.original.perform(proc () =
    for routine in restoration: computer.call(routine, {eax: slot, edx: 0})
    computer.call(loadCommentaryAt, noRegisters))
  computer.memory.exchangeClubNames
  result = pair.findDifference(isRestored = true)
  pair.close

proc keepsRecord(keptBugs: set[Bug]): bool =
  ## Is the dearest transfer of the world still the same after saving and restoring?
  const fee = 99_000_000.0
  let player = restore(mainMenu)
  let memory = player.computer.memory
  let shelf = player.computer.newShelf(keptBugs)
  memory.write(dearestFeeAt.listed, fee)
  player.perform(proc () =
    player.computer.saveSilently
    memory.write(dearestFeeAt.listed, 0.0)
    shelf.restore(SlotNumber(slot)))
  result = memory.read(dearestFeeAt.listed, float64) == fee
  player.close

suite "slots":
  for month in months:
    let path = seasonFolder / month
    test "are restored as by the original in " & month:
      if fileExists(path): check findDifferenceInRestoring(path) == "" else: skip()
  test "are restored as by the original":
    check findDifferenceInRestoring(mainMenu.makePath) == ""
    check findDifferenceInRestoring(severalManagers.makePath) == ""

  test "keep the dearest transfer, unless the original's bug is kept":
    check keepsRecord({})
    check not keepsRecord({forgottenRecordTransfer})
