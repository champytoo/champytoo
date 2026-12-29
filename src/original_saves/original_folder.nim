## The games that the original has saved in a folder of the player's, made into the port's own.

import std/[options, os, strutils, tables]
import ../io/[databases, game_files, official_databases, texts]
import ../sim/[calendar, random, teams]
import ../sim/start/entries
import ../sim/transfers/wages
import ../ui/[languages, menus]
import ../world/[game_store, guests, landmarks, soundness, worlds]
import older_games, original_memory, sentences, stored_games, world_reader
import ../sim/games except Table
from ../sim/managers/boards import mendTrials

# --- Names of the slots ---
# They are in the file where the original keeps them all.

const slotNameSize* = 0x50

func slotNameIn(index: string; slot: int): string =
  ## The name of a slot, or none if the file is too short for it.
  let start = (slot - 1) * slotNameSize
  if index.len < start + slotNameSize: return
  let name = index[start ..< start + slotNameSize]
  name[0 ..< max(0, name.find('\0'))]

# --- Facts that are missing ---
# Version 2.81 of the original does not know them yet. For a game that it has saved they are made
# up here, and nobody who plays is likely to notice.

func namePeoples(game: var Game; entries: seq[TeamEntry]) =
  ## What the people of a country are called, such as "Italian", as in the database of the port.
  ## Clubs have their own name there.
  var peoples: tables.Table[string, string]
  for entry in entries: peoples[entry.team.longName] = entry.team.nationality
  for club in game.clubs.items.mitems:
    club.nationality = peoples.getOrDefault(club.longName, club.longName)

func limitWages(game: var Game) =
  ## The most that each club pays a player: what it can afford, to which version 2.93 comes closer
  ## every day.
  for id in game.clubs.ids:
    if game.isReal(id) and not game.isNational(id):
      game.clubs[id].wageLimit = game.affordableWage(id, table = none(TablePlace), kept = {})

func addMissingFacts(game: var Game; entries: seq[TeamEntry]) =
  ## `entries` are the teams of the database.
  game.namePeoples(entries)
  game.limitWages

# --- Importing a game ---
# Nothing of the original runs for it.

proc importGame*(read: FileReader; commentary: string; random: Random;
                 mixesUpClubs = false; keepsWrongYears = false): World =
  ## `commentary` is the file with the sentences for the matches, which the original keeps among the
  ## names. A saved game does not have the state of the random numbers: it goes on with these.
  ## The last two are for a comparison with the original.
  let memory = newOriginalMemory()
  memory.restore(read)
  memory.loadCommentary(commentary)
  var histories: Histories
  for file, contents in histories.mpairs: contents = read($file)
  result = memory.readWorld(histories)
  result.random = random
  result.game.mendTrials
  result.game.findTeams(result.names, mixesUpClubs)
  if not keepsWrongYears:
    for annals in result.playerAnnals.items.mitems: annals.career.correctYears(result.game.season)
  result.game.offeredClub = none(ClubId)
  result.lastSave = result.game.today
  result.forgetGuests # they are gone when the game is saved, but not their numbers

# --- Games in a folder ---
# Nothing is ever written there, and any file can be damaged or something else altogether.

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

proc failAsUnreadable(file: string) {.noreturn.} =
  fail tr("The file {file} cannot be read.", file = file.toUpperAscii)

proc readWhole(files: GameFiles; name: string): string =
  ## The contents of a file.
  let path = files.findPath(name)
  if path.isNone:
    fail tr("This saved game is not complete. There is no file {file}.", file = name.toUpperAscii)
  result = ""
  try:
    if getFileSize(path.get) > mostBytes: failAsDamaged()
    result = readFile(path.get)
  except OSError, IOError: failAsUnreadable(name)

proc readCommentary(official: ReadOfficial): string =
  try: official(commentaryFile)
  except IOError: failAsUnreadable(commentaryFile)

proc readTeams(official: ReadOfficial): seq[TeamEntry] =
  ## The teams of the port's own database.
  try: official(teamFile).readAnyDatabase.readTeams
  except IOError, DatabaseError: failAsUnreadable(teamFile)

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

proc hasOlderGames*(folder: string): bool =
  ## Are there games of 96/97? Nothing here can read those.
  folder.openGameFiles.findNames(factsFile, ".svg").len > 0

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
                        official.readCommentary, random)
    if format.version == version281:
      result.game.addMissingFacts(official.readTeams)
  except SavedGameError: raise
  except CatchableError, Defect: failAsDamaged() # Some number in it is one that cannot be.
  if result.findFault != "": failAsDamaged()
