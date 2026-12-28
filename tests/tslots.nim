## Saved games as the original writes and reads them, in the files and in memory.

import std/[options, os, strutils]
import host/[computer, disk, history_files, original_shelf, processor, saving_bridge]
import mode/game_shelf
import original_saves/[addresses, original_memory]
import sim/games except Player
import sim/bugs
import creations, pairs, player, states, suites

const
  slot = 1
  (yes, no) = (1, 0)
  restoration = [0x36804'u32, 0x36A20, 0x36DF8, 0x36F90, 0x370F8, 0x37238, 0x38294, 0x39B80,
                 0x3B0E4]
  loadCommentaryAt = 0x3C9AC'u32
  historyRoutines: array[HistoryFile, tuple[load, save: Address]] = [
    (0x3BDF4'u32, 0x3BE70'u32), (0x3BF80'u32, 0x3BFFC'u32), (0x3C65C'u32, 0x3C6E8'u32),
    (0x3C804'u32, 0x3C880'u32)]
  indexFile = "gamess16.idx"
  (readBestManagersAt, readIndexAt, writeIndexAt) = (0x365C4'u32, 0x36704'u32, 0x367A0'u32)
  deleteAt = 0x3C95C'u32
  dearestFeeAt = 0xA433B7'u32
  months = ["1997-08", "1998-02", "1998-06"]

proc findDifferentFile(pair: Pair): string =
  ## The name of a file that the two have written in different ways, or "".
  let names = pair.original.computer.disk.writtenFiles
  if names != pair.port.computer.disk.writtenFiles: return "other files"
  if names.len < ord(high(HistoryFile)) + 10: return "too few files"
  for name in names:
    if pair.original.computer.disk.readWritten(name) != pair.port.computer.disk.readWritten(name):
      return name
  ""

proc findDifferenceInSaving(snapshot: string): string =
  ## Save the same game in both ways. They have the same memory, so that also the addresses in the
  ## files are the same.
  var pair = newPair(snapshot)
  pair.ignoresAnswers = true
  for player in [pair.original, pair.port]:
    for name in player.computer.disk.writtenFiles:
      if name.startsWith("tmdata"): player.computer.disk.replaceWritten(name, "an older game")
  pair.begin(saveAt, {eax: ord(silently)}, "saving")
  result = pair.findDifferentFile
  if result == "": result = pair.findDifference(isRestored = true)
  pair.close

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

proc findDifferenceInIndex(): string =
  ## Make the list of slots, and delete a game from it.
  let pair = newPair(mainMenu)
  let (original, port) = (pair.original.computer, pair.port.computer)
  let shelf = port.newShelf(pageBugs)
  for computer in [original, port]: discard computer.disk.delete(indexFile)
  pair.original.perform(proc () =
    for routine in [readBestManagersAt, readIndexAt]: original.call(routine, noRegisters)
    original.call(deleteAt, {eax: slot})
    original.call(writeIndexAt, noRegisters))
  var slots: Slots
  pair.port.perform(proc () =
    {.cast(gcsafe).}: # this thread waits meanwhile
      shelf.readShared
      shelf.delete(SlotNumber(slot))
      slots = shelf.readSlots)
  check not slots[slot].isUsed and slots[slot].name == "Unused Game #1"
  let names = port.disk.writtenFiles
  result = if names != original.disk.writtenFiles: "other files"
           elif port.disk.readWritten(indexFile) != original.disk.readWritten(indexFile): indexFile
           else: pair.findDifference(isRestored = true)
  pair.close

proc findDifferentHistory(snapshot: string): string =
  ## Let both load the past of somebody, and save it as that of somebody else.
  var pair = newPair(snapshot, readsHistories = true)
  pair.ignoresAnswers = true
  for file, routines in historyRoutines:
    for (place, other) in [(0, 9), (57, 58), (200, 399)]:
      pair.begin(routines.load, {eax: slot, edx: place}, $file)
      pair.begin(routines.save, {eax: slot, edx: other}, $file)
  result = pair.findDifferentFile
  if result == "": result = pair.findDifference(isRestored = true)
  pair.close

proc compareQuestions(occasion: Occasion; answers: openArray[int]) =
  for answer in answers:
    var pair = newPair(mainMenu)
    pair.ignoresAnswers = true
    pair.begin(saveAt, {eax: ord(occasion)}, $occasion)
    pair.press(answer, $occasion & " answered")
    check pair.findDifferentFile == ""
    pair.close

suite "slots":
  test "are saved as by the original":
    check findDifferenceInSaving(mainMenu.makePath) == ""
    check findDifferenceInSaving(severalManagers.makePath) == ""
  for month in months:
    let path = seasonFolder / month
    test "are saved as by the original in " & month:
      if fileExists(path): check findDifferenceInSaving(path) == "" else: skip()
    test "are restored as by the original in " & month:
      if fileExists(path): check findDifferenceInRestoring(path) == "" else: skip()
  test "are restored as by the original":
    check findDifferenceInRestoring(mainMenu.makePath) == ""
    check findDifferenceInRestoring(severalManagers.makePath) == ""
  test "have the past of everybody":
    check findDifferentHistory(mainMenu.makePath) == ""
  test "have an index":
    check findDifferenceInIndex() == ""
  test "keep the dearest transfer, unless the original's bug is kept":
    check keepsRecord({})
    check not keepsRecord({forgottenRecordTransfer})
  test "are saved when the player wants it":
    compareQuestions(fourWeeksLater, [yes, no])
    compareQuestions(beforeStatistics, [yes, no])
    compareQuestions(afterStatistics, [doneControl])
