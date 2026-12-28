## Saved games of the original, as it restores them itself and as the port imports them.

import std/[options, os]
import host/[computer, disk, hosted_world, processor]
import creations, differences, imports, lone_days, pairs, player, states, suites
import io/official_files
import original_saves/[addresses, imported_games, original_memory, stored_games]
import sim/games except Player
import world/new_people
import world/worlds except Player

const
  slot = 1
  slotAt = 0xA44977'u32.listed
  restoration = [0x36804'u32, 0x36A20, 0x36DF8, 0x36F90, 0x370F8, 0x37238, 0x38294, 0x39B80,
                 0x3B0E4] ## what each takes from the files
  loadCommentaryAt = 0x3C9AC'u32
  months = ["1997-08", "1998-02", "1998-06"]

proc restoreByOriginal(saved: Computer): World =
  ## The game after a fresh start of the program.
  let player = restore(starting, originalOnly)
  let computer = player.computer
  computer.putGame(saved, slot)
  computer.memory.write(slotAt, uint8(slot))
  player.perform(proc () =
    for routine in restoration: computer.call(routine, {eax: slot, edx: 0})
    computer.call(loadCommentaryAt, noRegisters))
  computer.memory.exchangeClubNames
  result = computer.readWorld
  player.close

proc findDifferenceInRestoring(snapshot: string): string =
  ## Restore the same files in both ways.
  let player = restoreFrom(snapshot, originalOnly)
  let saved = player.computer
  let hosted = saved.restoreByOriginal
  let own = importGame(proc (file: string): string = saved.disk.readWritten(file.nameIn(slot)),
                       readFile(gameFolder / commentaryFile), random = hosted.random,
                       mixesUpClubs = true, keepsWrongYears = true)
  player.close
  own.noteDearestTransfer # The original forgets the dearest transfer that the world has seen.
  # The original does not keep these, and is still in its first menu. The import does not have
  # players who were made up for a match.
  hosted.game.isBeingSetUp = false
  (hosted.lastSave, hosted.plan, hosted.game.offeredClub) = (own.lastSave, own.plan, none(ClubId))
  discard hosted.forgetGuests
  for world in [hosted, own]: world.putInOrder
  findDifference(hosted, own)

suite "slots":
  for month in months:
    let path = seasonFolder / month
    test "are restored as by the original in " & month:
      if fileExists(path): check findDifferenceInRestoring(path) == "" else: skip()
  test "are restored as by the original":
    for state in [mainMenu, severalManagers]:
      check findDifferenceInRestoring(state.makePath) == ""
