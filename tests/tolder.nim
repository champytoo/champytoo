## Games that the other programs of the original have saved: the latest one, which opens them after
## their conversion, has to show the same as they do. The port has only a part in the conversion.

import std/[os, random, sequtils, strutils, tables]
import host/slot_storage
import io/official_files
import mode/game_shelf
import known_runs, other_programs, suites
import original_saves/[older_games, original_folder, stored_games]
import sim/teams
import world/soundness
import world/worlds except Player
from player import close, doneControl, gameFolder, newFolder, pictureChecksum, typeText

const
  small = SaveFormat(program: eightMegabytes, version: version293)
  oldSmall = SaveFormat(program: eightMegabytes, version: version281)
  old = SaveFormat(program: sixteenMegabytes, version: version281)
  elsewhere = [1, 2, 3, 4, 5] ## from the main menu, without going on or saving
  steps = 150
  firstDraws = 20_000 ## of random numbers, from Monday on
  deepest = 12 ## pages behind the main menu

type Both = object
  ## The same game in the program that has saved it, and in the latest one.
  other, latest: AnyProgram

proc convert(folder: string; format: SaveFormat): string =
  ## The same game in a new folder, for the latest program.
  result = newFolder()
  for file in listStoredFiles() & toSeq(HistoryFile).mapIt($it):
    let saved = readFile(folder / file.nameIn(slot, format.program))
    let converted = saved.toLatest(file, format)
    note(saved)
    note(converted)
    writeFile(result / file.nameIn(slot), converted)

proc openBoth(format: SaveFormat; folder, converted: string): Both =
  ## This changes the game in both folders.
  result = Both(other: openGame(format, folder), latest: openGame(latest, converted))

proc press(both: Both; number: int) =
  for program in [both.other, both.latest]:
    program.heard[] = Heard()[]
    program.press(number)

proc close(both: Both) =
  for program in [both.other, both.latest]: program.player.close

func hasNumber(text: string): bool = text.anyIt(it in Digits)

proc findDifference(both: Both): string =
  ## Version 2.93 words some pages in another way, and has more on some. But all numbers that are on
  ## a page of version 2.81 have to be there too.
  if both.other.format.version == version293:
    if both.other.player.pictureChecksum == both.latest.player.pictureChecksum: return
    return "another picture"
  let latest = both.latest.heard.texts.toCountTable
  for text, count in both.other.heard.texts.toCountTable:
    if text.hasNumber and latest.getOrDefault(text) < count: return "no " & text
  ""

proc walk(both: Both; seed: int): string =
  ## Go through any pages behind the main menu, and find where they differ.
  var dice = initRand(seed)
  var path: seq[int]
  for step in 1 .. steps:
    let numbers = both.other.controlNumbers
    if numbers.len == 0:
      for program in [both.other, both.latest]: program.player.typeText("Zoe") # who joins the game
      continue
    let isInMenu = both.other.isInMenu
    if isInMenu: path = @[]
    path.add(if isInMenu: dice.sample(elsewhere)
             elif path.len >= deepest and doneControl in numbers: doneControl
             else: dice.sample(numbers))
    for program in [both.other, both.latest]: program.setRandom(uint32(step))
    both.press(path[^1])
    let difference = both.findDifference
    if difference != "": return difference & " at " & $path
  ""

proc findDifferenceInPages(format: SaveFormat; folder: string): string =
  let converted = folder.convert(format)
  if isAlone(): return ""
  let both = openBoth(format, folder, converted)
  result = both.walk(seed = 1)
  both.close

proc read(folder: string; game: OriginalGame): World =
  readOriginalGame(folder, game, openOfficial(gameFolder), Random(state: 7))

proc findFaultInImport(format: SaveFormat; folder: string): string =
  ## What is wrong with the game in the port.
  let games = listOriginalGames(folder)
  if games.mapIt((it.program, it.slot)) != @[(format.program, slot)]: return "other games"
  let world = folder.read(games[0])
  if world.game.today != games[0].date: return "another day"
  for id, club in world.game.clubs:
    if club.nationality == "": return club.longName & " has no name for its people"
    if world.game.isReal(id) and not club.isNational and club.wageLimit <= 0:
      return club.longName & " pays no wages"
  world.findFault

proc isRefusedWhenCut(folder: string; format: SaveFormat; file: string): bool =
  ## Is the player told that something is wrong, if the last byte of a file is missing?
  let path = folder / file.nameIn(slot, format.program)
  let contents = readFile(path)
  writeFile(path, contents[0 .. ^2])
  result = false
  try: discard folder.read(OriginalGame(program: format.program, slot: slot))
  except SavedGameError: result = true
  writeFile(path, contents)

suite "a game of another program":
  comparedTest "is the same if the one for 8 megabytes has saved it":
    let folder = saveGame(small)
    check findFaultInImport(small, folder) == ""
    for file in listStoredFiles(): check folder.isRefusedWhenCut(small, file)
    check findDifferenceInPages(small, folder) == ""
  comparedTest "has the same numbers if version 2.81 has saved it":
    for format in [oldSmall, old]:
      if not format.isThere: skip()
      else:
        let folder = saveGame(format)
        check findFaultInImport(format, folder) == ""
        check findDifferenceInPages(format, folder) == ""
  comparedTest "goes on in the same way":
    ## Up to the first match, where they use what is before the start of a table.
    let folder = saveGame(small)
    let converted = folder.convert(small)
    if not isAlone():
      let both = openBoth(small, folder, converted)
      for program in [both.other, both.latest]:
        program.setRandom(7)
        program.goOn(firstDraws)
      check both.other.heard.draws[0 ..< firstDraws] == both.latest.heard.draws[0 ..< firstDraws]
      both.close
