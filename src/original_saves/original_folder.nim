## The games that the original has saved in a folder of the player's. Nothing is ever written there,
## and any file can be damaged or something else altogether.

import std/[options, os, strutils]
import ../io/[databases, game_files, official_databases, official_files, texts]
import ../sim/[calendar, random]
import ../ui/[languages, start_menu]
import ../world/[saved_games, soundness, worlds]
import imported_games, missing_facts, older_games, slot_names, stored_games

type OriginalGame* = object
  ## A game that one of the original's programs has saved.
  program*: OriginalProgram
  version*: Option[GameVersion] ## none if it is another one, whose games nobody can read
  slot*: int
  name*: string ## as the player called it
  date*: Option[Date] ## the day in the game, if it can be told

const
  mostBytes = 64 * 1024 * 1024 ## The largest file of the original has a quarter of that.
  indexNames: array[OriginalProgram, string] = ["gamess16.idx", "gamess8.idx"]

proc fail(text: string) {.noreturn.} = raise newException(SavedGameError, text)

proc failAsDamaged() {.noreturn.} = fail tr"This saved game is damaged."

proc readWhole(files: GameFiles; name: string): string =
  ## The contents of a file.
  let path = files.findPath(name)
  if path.isNone:
    fail tr("This saved game is not complete. There is no file {file}.", file = name.toUpperAscii)
  result = ""
  try:
    if getFileSize(path.get) > mostBytes: failAsDamaged()
    result = readFile(path.get)
  except OSError, IOError: fail tr("The file {file} cannot be read.", file = name.toUpperAscii)

proc readSlotName(files: GameFiles; game: OriginalGame): string =
  ## What the player called a game, if the file with the names is there.
  try: result = files.readWhole(indexNames[game.program]).slotNameIn(game.slot).decode
  except SavedGameError: discard
  if result == "": result = tr("Game #{slot}", slot = game.slot)

proc listOriginalGames*(folder: string): seq[OriginalGame] =
  ## Whether a game can be read only shows when somebody wants it.
  let files = openGameFiles(folder)
  result = @[]
  for program in OriginalProgram:
    for slot in SlotNumber.low .. SlotNumber.high:
      let facts = factsFile.nameIn(slot, program)
      if files.findPath(facts).isNone: continue
      var game = OriginalGame(program: program, slot: slot)
      game.name = files.readSlotName(game)
      try:
        let contents = files.readWhole(facts)
        (game.version, game.date) = (contents.findVersion, contents.readDate)
      except SavedGameError: discard # so it is not known
      result.add game

proc readOriginalGame*(folder: string; game: OriginalGame; official: ReadOfficial;
                       random: Random): World =
  ## One of these games, which goes on with these random numbers. `official` gives the files that
  ## the port comes with. Raises a `SavedGameError` if the game is no good.
  let files = openGameFiles(folder)
  let version = files.readWhole(factsFile.nameIn(game.slot, game.program)).findVersion
  if version.isNone:
    fail tr"This game was not saved by version 2.81 or 2.93, and others cannot be imported."
  let format = SaveFormat(program: game.program, version: version.get)
  try:
    result = importGame(proc (file: string): string =
                          files.readWhole(file.nameIn(game.slot, game.program))
                            .toLatest(file, format),
                        official(commentaryFile), random)
    if format.version == version281:
      result.game.addMissingFacts(official("tmdata.db1").readDatabase.readTeams)
  except SavedGameError: raise
  except CatchableError, Defect: failAsDamaged() # Some number in it is one that cannot be.
  if result.findFault != "": failAsDamaged()
