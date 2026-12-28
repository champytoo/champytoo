## Deals about players that version 2.81 of the original has saved. Players are rarely given in
## exchange, so one is written into a saved game: what the port reads of it has to be what version
## 2.81 makes of it on the next day.

import std/[algorithm, options, os, sequtils]
import io/official_files
import mode/game_shelf
import known_runs, other_programs, suites
import original_saves/[original_folder, stored_games]
import sim/[deals, teams]
import world/worlds except Player
from player import close, gameFolder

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
