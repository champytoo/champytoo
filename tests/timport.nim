## Games that the original has saved, imported without it, against those in its memory.

import std/[options, os]
import host/[computer, disk, hosted_world, imported_games, live_facts, sentences,
             slot_storage, stored_games]
import suites
import world/differences
import world/worlds except Player
from player import close, computer, gameFolder
from states import restoreFrom, seasonFolder

const months = ["1997-08", "1998-02", "1998-06"] ## of a season that was recorded

func forgetGuests(world: World): int =
  ## Take the players who were made up for a match out of the reports, and count them.
  for report in world.reports.mitems:
    for names in report.names.mitems:
      for name in names.mitems:
        if name.player.isSome and int(name.player.get) >= world.game.players.len:
          name.player = none(PlayerId)
          inc result

proc findDifferenceInImport(month: string): string =
  ## Save the game that the original has in its memory, and import it.
  let player = restoreFrom(seasonFolder / month)
  defer: player.close
  let computer = player.computer
  let slot = computer.memory.readSlot
  computer.saveSlot(slot)
  let whole = computer.readWorld
  let imported = importGame(
    proc (file: string): string = computer.disk.readWritten(file.nameIn(slot)),
    readFile(gameFolder / commentaryFile), random = Random(state: 7), mixesUpClubs = true)
  if imported.random != Random(state: 7): return "other random numbers"
  if imported.lastSave != imported.game.today: return "it was not saved today"
  # The files do not have these.
  (imported.random, imported.lastSave) = (whole.random, whole.lastSave)
  whole.game.offeredClub = none(ClubId)
  if whole.forgetGuests == 0: return "nobody was made up for a match"
  findDifference(whole, imported)

suite "a saved game of the original":
  test "is the same after its import":
    for month in months:
      if not fileExists(seasonFolder / month): skip()
      else: check findDifferenceInImport(month) == ""
