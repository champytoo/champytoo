## Games that the original has saved, imported without it, against those in its memory. Whatever is
## wrong with their files, the player is told so.

import std/[options, os, strutils, times]
import host/[computer, disk, hosted_world, imported_games, live_facts, original_folder, sentences,
             slot_index, slot_storage, stored_games]
import io/official_files
import mode/game_shelf
import offices/own_shelf
import suites
import world/[differences, game_store, soundness]
import world/worlds except Player
from player import close, computer, gameFolder, newFolder
from states import restoreFrom, seasonFolder

const
  months = ["1997-08", "1998-02", "1998-06"] ## of a season that was recorded
  slot = 3
  name = "The lads"
  indexFile = "GAMESS16.IDX"
  damaged = "This saved game is damaged."

func forgetGuests(world: World): int =
  ## Take the players who were made up for a match out of the reports, and count them. Behind the
  ## squads are some too.
  func isGone(player: Option[PlayerId]): bool =
    player.isSome and int(player.get) >= world.game.players.len
  for club in world.game.clubs.items.mitems:
    for member in club.squad.mitems:
      if member.isGone: member = none(PlayerId)
  for report in world.reports.mitems:
    for names in report.names.mitems:
      for name in names.mitems:
        if name.player.isGone:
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
  if imported.findFault != "": return "the import has a fault at " & imported.findFault
  if imported.random != Random(state: 7): return "other random numbers"
  if imported.lastSave != imported.game.today: return "it was not saved today"
  # The files do not have these.
  (imported.random, imported.lastSave) = (whole.random, whole.lastSave)
  whole.game.offeredClub = none(ClubId)
  if whole.forgetGuests == 0: return "nobody was made up for a match"
  findDifference(whole, imported)

func nameOf(file: string): string = file.nameIn(slot).toUpperAscii
  ## In large letters, as DOS writes it.

proc saveOriginal(): string =
  ## A folder with the game of a snapshot in it, as the original saves it.
  let player = restoreFrom(seasonFolder / months[1])
  defer: player.close
  let computer = player.computer
  let last = computer.memory.readSlot
  result = newFolder()
  computer.saveSlot(last)
  computer.memory.writeSlotName(slot, name)
  computer.saveSlotNames
  for file in listStoredFiles():
    writeFile(result / file.nameOf, computer.disk.readWritten(file.nameIn(last)))
  for file in HistoryFile:
    writeFile(result / nameOf($file), computer.disk.readWritten(file.nameIn(last)))
  writeFile(result / indexFile, computer.disk.readWritten("gamess16.idx"))

proc listContents(folder: string): seq[(string, BiggestInt, Time)] =
  for path in walkFiles(folder / "*"):
    result.add (path, getFileSize(path), getLastModificationTime(path))

proc readGame(folder: string): World =
  readOriginalGame(folder, OriginalGame(program: sixteenMegabytes, slot: slot),
                   openOfficial(gameFolder), Random(state: 7))

proc refusal(folder: string): string =
  ## What the player hears about the game in a folder.
  try:
    let fault = folder.readGame.findFault
    if fault != "": return "a fault at " & fault
  except SavedGameError as error: return error.msg

proc refusalOf(folder, file: string; change: proc (contents: var string)): string =
  ## The same while a file is different.
  let path = folder / file.nameOf
  let before = readFile(path)
  var contents = before
  contents.change
  writeFile(path, contents)
  result = folder.refusal
  writeFile(path, before)

proc newShelf(folder: string): GameShelf =
  ## The saved games of the port in a folder.
  let world = World(random: Random(state: 7))
  result = world.newShelf(newGameStore(folder), gameFolder)
  result.readShared

proc spoil(contents: var string; random: var Random) =
  ## Put any bytes in a place.
  let start = random.below(contents.len - 8)
  for place in start ..< start + 8: contents[place] = char(random.below(256))

suite "a saved game of the original":
  test "is the same after its import":
    for month in months:
      if not fileExists(seasonFolder / month): skip()
      else: check findDifferenceInImport(month) == ""

suite "the folder of the original":
  let isRecorded = fileExists(seasonFolder / months[1])
  let folder = if isRecorded: saveOriginal() else: ""

  test "has games that can be kept":
    if not isRecorded: skip()
    else:
      let own = newFolder()
      let before = folder.listContents
      let shelf = newShelf(own)
      let games = shelf.listOriginalGames(folder)
      check games.len == 1
      check (games[0].program, games[0].slot, games[0].name) == (sixteenMegabytes, slot, name)
      shelf.importGame(folder, games[0], into = 5)
      check folder.listContents == before
      check shelf.readSlots[5].name == name
      let later = newShelf(own)
      check later.readSlots[5] == Slot(name: name, isUsed: true)
      let world = newGameStore(own).restore(5)
      check games[0].date.isSome and games[0].date == world.game.today
      check findDifference(world, folder.readGame) == ""
  test "can have none":
    check listOriginalGames(newFolder()).len == 0
    check listOriginalGames(newFolder() / "nowhere").len == 0
  test "can lack a file":
    if not isRecorded: skip()
    else:
      for file in ["pldata", "mghist"]:
        moveFile(folder / file.nameOf, folder / "OTHER")
        check folder.refusal == "This saved game is not complete. There is no file " &
          file.nameOf & "."
        moveFile(folder / "OTHER", folder / file.nameOf)
      removeFile(folder / indexFile)
      check listOriginalGames(folder)[0].name == "Game #3"
  test "can have files that are cut off or too long":
    if not isRecorded: skip()
    else:
      for file in listStoredFiles():
        if file == factsFile: continue
        for length in [0, 3, 1000]:
          check folder.refusalOf(file, proc (contents: var string) =
            contents.setLen(min(length, contents.len - 1))) == damaged
        check folder.refusalOf(file, proc (contents: var string) =
          contents.setLen(contents.len - 1)) == damaged
        check folder.refusalOf(file, proc (contents: var string) = contents.add '\0') == damaged
      for file in HistoryFile:
        check folder.refusalOf($file, proc (contents: var string) =
          contents.setLen(contents.len div 100)) == damaged
  test "can be of another version":
    if not isRecorded: skip()
    else:
      let said = folder.refusalOf(factsFile, proc (contents: var string) = contents.setLen(470))
      check said == "This game was not saved by version 2.81 or 2.93, " &
        "and others cannot be imported."
  test "can have impossible numbers in its files":
    if not isRecorded: skip()
    else:
      for file in ["nmdata", "cpdata", "tmdata", "pldata", "mgdata"]: # which begin with a count
        check folder.refusalOf(file, proc (contents: var string) =
          contents[0 .. 1] = "\xFF\xFF") == damaged
      check folder.refusalOf("nmdata", proc (contents: var string) =
        contents[2] = '\1') == damaged
      check folder.refusalOf("nmdata", proc (contents: var string) =
        contents[^180000 .. ^179997] = "\xFF\xFF\xFF\xFF") == damaged
  test "can have any nonsense in its files":
    ## Not all of it can be told from a good game, but nothing else may happen.
    if not isRecorded: skip()
    else:
      var random = Random(state: 5)
      for file in listStoredFiles():
        for _ in 1 .. 3:
          let said = folder.refusalOf(file, proc (contents: var string) = contents.spoil(random))
          check said in ["", damaged]
