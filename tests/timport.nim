## Games that the original has saved, imported without it, against those in its memory. Whatever is
## wrong with their files, the player is told so.

import std/[options, os, strutils, times]
import host/[computer, disk, hosted_world, live_facts, slot_index, slot_storage]
import io/official_files
import mode/game_shelf
import offices/[own_autosave, own_shelf]
import differences, suites
import original_saves/[imported_games, original_folder, sentences, stored_games]
import world/[game_store, saved_games, soundness]
import world/worlds except Player
from player import close, computer, gameFolder, newFolder
from states import restoreFrom, seasonFolder, seasonsFolder

const
  months = ["1997-08", "1998-02", "1998-06"] ## of a season that was recorded
  slot = 3
  name = "The lads"
  indexFile = "GAMESS16.IDX"
  damaged = "This saved game is damaged."

type YearsOfPlayer = tuple[name: string, before, after: seq[int]]
  ## The latest years in a career, before and after its correction.

func forgetGuests(world: World): int =
  ## Take the players who were made up for a match out of the squads, or from behind them, and count
  ## them. No report leads to them either: the files do not have them.
  world.formerGuests = @[]
  for report in world.reports.mitems:
    for names in report.names.mitems:
      for name in names.mitems:
        if name.player.isSome and int(name.player.get) >= world.game.players.len:
          name.player = none(PlayerId)
  result = 0
  for club in world.game.clubs.items.mitems:
    for member in club.squad.mitems:
      if member.isSome and int(member.get) >= world.game.players.len:
        member = none(PlayerId)
        inc result

proc importFrom(computer: Computer; keepsWrongYears: bool): World =
  ## The game that the original has saved in its slot.
  let slot = computer.memory.readSlot
  importGame(proc (file: string): string = computer.disk.readWritten(file.nameIn(slot)),
             readFile(gameFolder / commentaryFile), random = Random(state: 7), mixesUpClubs = true,
             keepsWrongYears = keepsWrongYears)

proc findDifferenceInImport(month: string): string =
  ## Save the game that the original has in its memory, and import it. Only the wrong years in the
  ## careers of three players are kept here; `findChangedCareers` is about those.
  let player = restoreFrom(seasonFolder / month)
  defer: player.close
  let computer = player.computer
  computer.saveSlot(computer.memory.readSlot)
  let whole = computer.readWorld
  let imported = computer.importFrom(keepsWrongYears = true)
  if imported.findFault != "": return "the import has a fault at " & imported.findFault
  if imported.random != Random(state: 7): return "other random numbers"
  if imported.lastSave != imported.game.today: return "it was not saved today"
  # The files do not have these.
  (imported.random, imported.lastSave) = (whole.random, whole.lastSave)
  whole.game.offeredClub = none(ClubId)
  if whole.forgetGuests == 0: return "nobody was made up for a match"
  findDifference(whole, imported)

func latestYears(world: World; id: PlayerId): seq[int] =
  for season in world.playerAnnals[id].career: result.add season.year
  result.setLen(min(result.len, 4))

proc findChangedCareers(snapshot: string): seq[YearsOfPlayer] =
  ## The players with other years in their careers after an import than in the original.
  let player = restoreFrom(snapshot)
  defer: player.close
  let computer = player.computer
  computer.saveSlot(computer.memory.readSlot)
  let original = computer.importFrom(keepsWrongYears = true)
  let imported = computer.importFrom(keepsWrongYears = false)
  result = @[]
  for id, somebody in original.game.players:
    if original.playerAnnals[id].career != imported.playerAnnals[id].career:
      result.add (somebody.secondName, original.latestYears(id), imported.latestYears(id))
    imported.playerAnnals[id].career = original.playerAnnals[id].career
  doAssert findDifference(original, imported) == ""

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
  result = @[]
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
  ""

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
  result = world.newShelf(newGameStore(folder), gameFolder, newAutosave(""))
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

  test "has the right year for the last season before it began":
    for (snapshot, changed) in {
        seasonFolder / months[0]:
          @[("Stewart", @[2098, 1995, 1995, 1994], @[1996, 1995, 1995, 1994])],
        {france, italy, spain}.seasonsFolder / "1998-08": # when a season has been added
          @[("Stroppa", @[1997, 1900, 1995, 1994], @[1997, 1996, 1995, 1994]),
            ("Visentin", @[1997, 1900, 1995, 1994], @[1997, 1996, 1995, 1994])]}:
      if not fileExists(snapshot): skip()
      else: check findChangedCareers(snapshot) == changed

suite "a late season":
  test "is the same after the port has saved it":
    if not fileExists(seasonFolder / "1998-05"): skip()
    else:
      let player = restoreFrom(seasonFolder / "1998-05")
      let late = player.computer.readWorld
      player.close
      check late.transfers.len > 0 and late.reports.len > 0
      check findDifference(late, readSavedGame(late.toSavedGame("Late"))) == ""

suite "the folder of the original":
  let isRecorded = fileExists(seasonFolder / months[1])
  let folder = if isRecorded: saveOriginal() else: ""

  test "has games that can be kept":
    if not isRecorded: skip()
    else:
      let own = newFolder()
      let before = folder.listContents
      let shelf = newShelf(own)
      let games = shelf.look(folder).get.games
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
