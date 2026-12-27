## The games that the original has saved in a folder of the player's. Nothing is ever written there,
## and any file can be damaged or something else altogether.

import std/[options, os, strutils]
import ../io/[game_files, texts]
import ../mode/game_shelf
import ../sim/random
import ../world/[soundness, worlds]
import imported_games, slot_names, stored_games

const
  mostBytes = 64 * 1024 * 1024 ## The largest file of the original has a quarter of that.
  damaged = "This saved game is damaged."
  indexNames: array[OriginalProgram, string] = ["gamess16.idx", "gamess8.idx"]

proc fail(text: string) {.noreturn.} = raise newException(SavedGameError, text)

proc readWhole(files: GameFiles; name: string): string =
  ## The contents of a file.
  let path = files.findPath(name)
  if path.isNone:
    fail "This saved game is not complete. There is no file " & name.toUpperAscii & "."
  try:
    if getFileSize(path.get) > mostBytes: fail damaged
    result = readFile(path.get)
  except OSError, IOError: fail "The file " & name.toUpperAscii & " cannot be read."

proc readSlotName(files: GameFiles; game: OriginalGame): string =
  ## What the player called a game, if the file with the names is there.
  try: result = files.readWhole(indexNames[game.program]).slotNameIn(game.slot).decode
  except SavedGameError: discard
  if result == "": result = "Game #" & $game.slot

proc listOriginalGames*(folder: string): seq[OriginalGame] =
  ## Whether a game can be read only shows when somebody wants it.
  let files = openGameFiles(folder)
  for program in OriginalProgram:
    for slot in SlotNumber.low .. SlotNumber.high:
      let facts = factsFile.nameIn(slot, program)
      if files.findPath(facts).isNone: continue
      var game = OriginalGame(program: program, slot: slot)
      game.name = files.readSlotName(game)
      try: game.date = files.readWhole(facts).readDate
      except SavedGameError: discard # so it is not known
      result.add game

proc readOriginalGame*(folder: string; game: OriginalGame; commentary: string;
                       random: Random): World =
  ## One of these games, which goes on with these random numbers. See `imported_games.nim` for the
  ## commentary. Raises a `SavedGameError` if it is no good.
  if game.program == eightMegabytes:
    fail "Games of the program for 8 megabytes of memory cannot be imported yet."
  let files = openGameFiles(folder)
  if not files.readWhole(factsFile.nameIn(game.slot, game.program)).isOfThisVersion:
    fail "This game was not saved by version 2.93, and others cannot be imported yet."
  try:
    result = importGame(proc (file: string): string =
                          files.readWhole(file.nameIn(game.slot, game.program)),
                        commentary, random)
  except SavedGameError: raise
  except CatchableError, Defect: fail damaged # Some number in it is one that cannot be.
  if result.findFault != "": fail damaged
