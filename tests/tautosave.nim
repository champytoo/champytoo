## Going on from an autosave has to be the same as never having stopped.

import std/[monotimes, os, tables, times, unittest]
import app/autosave
import host/[computer, current_game, disk]
import comparison, player, states

const
  goOnControl = 0
  noControl = 0
  saveControl = 0
  optionsControl = 6
  otherSlot = "pldata2.s16"
  playersSave = "gndata1.s16"
  mainMenuControls = [0, 1, 2, 3, 4, 5, 6]

proc writtenFiles(player: Player): Table[string, string] =
  for name in player.computer.disk.writtenFiles:
    result[name] = player.computer.disk.readWritten(name)

proc playTwoDays(player: Player) =
  ## Do not quit, then leave each page and menu until two days have gone by.
  player.press(noControl)
  var days = 0
  while days < 2:
    if player.controlNumbers == mainMenuControls:
      player.press(goOnControl)
      inc days
    else: player.press(doneControl)

suite "autosave":
  let start = getMonoTime()
  let muchLater = start + initDuration(hours = 1)
  let path = newFolder() / "autosave"
  var kept = newAutosave(path, start)
  let player = restore(mainMenu)
  let disk = player.computer.disk
  player.computer.onSaved(proc (computer: Computer) =
    {.cast(gcsafe).}: kept.playerSaved = true) # this thread waits meanwhile

  proc startAgain(): tuple[player: Player, goesOn: bool] =
    ## A new computer with the same files, and whether it goes on from the autosave.
    result.player = newPlayer(writtenFolder = disk.writtenFolder)
    result.goesOn = kept.restore(result.player.computer)

  test "nothing is kept without a game":
    kept.save(restore(created).original, start)
    check not fileExists(path)

  test "the game is kept after a while, and when the player has saved":
    disk.replaceWritten(otherSlot, "another game")
    check not kept.isDue(player.computer, start)
    check kept.isDue(player.computer, muchLater)
    kept.save(player.original, muchLater)
    check not kept.isDue(player.computer, muchLater)
    player.press(optionsControl)
    player.press(saveControl)
    check kept.isDue(player.computer, muchLater)
    kept.save(player.original, muchLater)

  test "playing on is the same with and without a new start":
    player.playTwoDays
    disk.replaceWritten(otherSlot, "changed since")
    let files = player.writtenFiles
    let (other, goesOn) = startAgain()
    check goesOn
    other.playTwoDays
    check firstDifference(player, other) == ""
    check other.writtenFiles == files

  test "an autosave that does not fit is not used":
    let saved = disk.readWritten(playersSave)
    disk.replaceWritten(playersSave, saved & "newer")
    check not startAgain().goesOn # it would replace a newer save
    disk.replaceWritten(playersSave, saved)
    check startAgain().goesOn
    kept.setAside
    check not startAgain().goesOn
    writeFile(path, "no snapshot")
    check not startAgain().goesOn
