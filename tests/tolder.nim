## Saved games of the other programs of the original: v2.81, and those for computers with 8 MB.

import std/[algorithm, options, os, random, sequtils, strutils, tables]
import helpers/[known_runs, other_programs, suites]
import host/slots
import io/game_files
import original_saves/[older_games, original_folder, stored_games]
import sim/teams
import sim/transfers/deals
import world/[game_store, soundness]
import world/worlds except Player
from helpers/player import close, doneControl, gameFolder, newFolder, pictureChecksum, typeText

# --- Other programs ---
# Games that the other programs of the original have saved: the latest one, which opens them after
# their conversion, has to show the same as they do. The port has only a part in the conversion.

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

# --- Deals of v2.81 ---
# Deals about players that version 2.81 of the original has saved. Players are rarely given in
# exchange, so one is written into a saved game: what the port reads of it has to be what version
# 2.81 makes of it on the next day.

const
  transfersSize: array[OriginalProgram, int] = [4000 * 17, 2000 * 17]
  (tradeCount, place) = (8, 14) ## in a squad
  (dealSize, mostDeals) = (673, 250)
  (wage, exchangedWage, contractYear) = (23_000, 17_000, 99'u8)

type Trade = object
  player, exchanged: PlayerId
  buyer: ClubId ## of the player: the other one goes the other way

proc read(folder: string; program: OriginalProgram): World =
  readOriginalGame(folder, OriginalGame(program: program, slot: slot), openOfficial(gameFolder),
                   Random(state: 7))

func bytes(number: int32): string =
  result = ""
  for place in 0 .. 3: result.add char(number shr (8 * place) and 0xFF)

func link(id: PlayerId or ClubId): string = int32(id).bytes[0 .. 1]

func contract(wage: int32): string =
  ## One without bonuses and clauses.
  wage.bytes & "\x0C\x08\x61" & "\x01\x06" & char(contractYear) & newString(13)

func dealBytes(trade: Trade): string =
  ## A deal that both clubs and the players have agreed to, up to the signature, in the form of
  ## version 2.81: one player for the other, and no money.
  const (noPlayer, worth, room) = ("\xFF\xFF", 500_000'i32, 31)
  let exchange = trade.exchanged.link & noPlayer & worth.bytes & exchangedWage.int32.contract
  let bid = trade.buyer.link & "\x0B\x08\x61" & "\x01" & worth.bytes & "\0" & "\x01" & exchange &
    newString(2 * room) & noPlayer & "\x01" & "\x01" & "\0" & wage.int32.contract
  result = trade.player.link & "\x03" & "\0\0\x01" & "\0" & bid
  result.add newString(dealSize - 1 - result.len) & "\x01"

proc addDeal(folder: string; format: SaveFormat; trade: Trade) =
  let path = folder / "trdata".nameIn(slot, format.program)
  var contents = readFile(path)
  let start = transfersSize[format.program] + 2
  let count = ord(contents[start + mostDeals * dealSize])
  for i, letter in trade.dealBytes: contents[start + count * dealSize + i] = letter
  contents[start + mostDeals * dealSize] = char(count + 1)
  writeFile(path, contents)

func findTrades(game: Game): seq[Trade] =
  ## Between clubs of the same divisions, two by two.
  var waiting: Option[(CompetitionId, PlayerId)]
  result = @[]
  for id, club in game.clubs:
    let member = club.squad[place]
    if club.division.isNone or game.isLedByHuman(id) or result.len == tradeCount: continue
    if member.isNone or game.players[member.get].club != some(id): continue
    if waiting.isSome and waiting.get[0] == club.division.get:
      result.add Trade(player: waiting.get[1], exchanged: member.get, buyer: id)
      waiting = none((CompetitionId, PlayerId))
    else: waiting = some((club.division.get, member.get))

func readWages(world: World; trade: Trade): array[2, float] =
  ## What both players are offered.
  let bid = world.deals[world.deals.findDeal(trade.player).get].bids[0]
  [bid.contract.get.wage, bid.exchanges[0].contract.get.wage]

func isDone(game: Game; trade: Trade): bool =
  game.players[trade.player].club == some(trade.buyer)

proc passDayWith(format: SaveFormat; folder: string): World =
  ## The game as version 2.81 leaves it after it has carried out the deals.
  let version = openGame(format, folder)
  version.passDay
  result = version.saveGame.read(format.program)
  version.player.close

suite "a deal of version 2.81":
  comparedTest "pays the players what that version pays them":
    for program in OriginalProgram:
      let format = SaveFormat(program: program, version: version281)
      if not format.isThere: skip()
      else:
        let folder = saveGame(format)
        let trades = folder.read(program).game.findTrades
        for trade in trades: folder.addDeal(format, trade)
        for path in toSeq(folder.walkDirRec).sorted: note(readFile(path))
        let before = folder.read(program)
        for trade in trades:
          check before.readWages(trade) == [float(wage), float(exchangedWage)]
        if isAlone(): continue
        let after = passDayWith(format, folder).game
        let done = trades.filterIt(after.isDone(it)) # Some do not like the other club.
        check done.len > 1
        for trade in done:
          check before.readWages(trade) ==
            [after.players[trade.player].wage, after.players[trade.exchanged].wage]
