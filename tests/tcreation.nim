## A new game as the port creates it from the official files, against the original's own way, after
## each step.

import std/options
import host/[computer, disk, fixes, guest_memory, layout, live_game,
    original_competition_archive, original_shelf, processor]
import mode/[competition_info, game_shelf]
import sim/games except Player
import sim/[competition_past, lists, teams]
import creations, forgotten, pairs, states, suites
from player import Player, close, computer, gameFolder, newPlayer, perform, start
import world/creation
from world/worlds import Random, World

type Loading = tuple[routine: Address, slot, mode: int]

const
  slot = 1
  stepCountAt = 0xA06EE8'u32.listed ## The original divides by it to show how far loading is.
  stepsForNew = 0x7B'i32
  leaguesOfGames = [{england, italy, spain}, {scotland, germany, france},
                    {netherlands, belgium, portugal}]
  loadings: array[LoadingStep, seq[Loading]] = [
    @[(0x37238'u32, 0, 1)], @[(0x38294'u32, 0, 1), (0x37238'u32, 0, 2)], @[(0x39B80'u32, 0, 1)],
    @[(0x3B0E4'u32, 0, 1)], @[(0x3BC1C'u32, 0, 0)], @[(0x3BD60'u32, slot, 0)],
    @[(0x3BEEC'u32, slot, 0)], @[(0x3C078'u32, slot, 0), (0x3C10C'u32, slot, 0)],
    @[(0x3C770'u32, slot, 0)], @[(0x3C9AC'u32, 0, 0)],
    @[(0x46014'u32, 0, 0)]]

proc findDifferentHistory(pair: Pair; step: LoadingStep): string =
  ## The name of a history that the two have written in different ways, or "". When the game has
  ## begun, managers have already lost players: it has the numbers of their names, and several names
  ## can be the same.
  for name in ["mchfax", "clhist", "plhist", "mghist"]:
    let file = name & $slot & ".s16"
    if step == beginGame and name == "mghist": continue
    if pair.original.computer.disk.readWritten(file) != pair.port.computer.disk.readWritten(file):
      return file

proc begin(computer: Computer; shelf: GameShelf; leagues: set[Country]) =
  ## All that comes before the first step.
  shelf.beginStart
  shelf.readShared
  shelf.keepLeagues(leagues)
  shelf.choose(some(SlotNumber(slot)))
  shelf.beginLoading(isNew = true)
  computer.memory.write(stepCountAt, stepsForNew)

proc create(player: Player; step: LoadingStep) =
  ## Do a step by the original's own routines.
  let computer = player.computer
  player.perform(proc () =
    for (routine, slot, mode) in loadings[step]: computer.call(routine, {eax: slot, edx: mode}))

proc keepSome(memory: GuestMemory) =
  ## Let clubs keep players of whom nobody knows when they came. There is none in the files.
  for id in memory.readGame.players.ids:
    var player = memory.readPlayer(id)
    if player.joined.isSome or int(id) mod 5 != 0: continue
    player.transferStatus = keptByClub
    memory.writePlayer(id, player)

proc findDifference(leagues: set[Country]; last: LoadingStep): string =
  ## Create a game in both ways up to a step, and tell what differs first, or "".
  let pair = newPair(starting)
  pair.setForgotten
  defer: pair.close
  for player in [pair.original, pair.port]:
    let computer = player.computer
    let shelf = computer.newShelf(pageBugs)
    player.perform(proc () = computer.begin(shelf, leagues))
  let shelf = pair.port.computer.newShelf(pageBugs)
  for step in loadCompetitions .. last:
    if step == beginGame:
      for player in [pair.original, pair.port]: player.computer.memory.keepSome
    pair.original.create(step)
    let next = step
    pair.port.perform(proc () = shelf.load(SlotNumber(slot), next))
    if step == loadCompetitions: continue # The original does most of it once more with the teams.
    result = pair.findDifference(hasBegun = step == beginGame)
    if result != "": return $step & ": " & result
    if step >= loadCommentary: result = pair.findDifferentHistory(step)
    if result != "": return

proc createWithoutBugs(leagues: set[Country]): Player =
  ## Everything up to where the game begins, as a player gets it.
  result = newPlayer()
  let computer = result.computer
  let shelf = computer.newShelf(keptBugs = {})
  result.start
  result.perform(proc () = computer.begin(shelf, leagues))
  result.perform(proc () =
    for step in loadCompetitions .. loadCommentary: shelf.load(SlotNumber(slot), step))

suite "a new game":
  for leagues in leaguesOfGames:
    test "is loaded as by the original with " & $leagues:
      check findDifference(leagues, last = loadCommentary) == ""
  test "begins as in the original":
    check findDifference({england, germany}, last = beginGame) == ""

func countNewManagers(game: Game): int =
  ## Of clubs, not of countries.
  for club in game.clubs.items:
    if not club.isNational and club.matchesToProve > 0: inc result

proc knowsPast(player: Player; name, club: string): bool =
  ## Is there a past season of somebody with only one name?
  const historySize = 0x2D0
  let histories = player.computer.disk.readWritten("plhist" & $slot & ".s16")
  let game = player.computer.memory.readGame
  for id, somebody in game.players:
    if somebody.secondName == name and game.clubs[somebody.club.get].longName == club:
      return histories[historySize * int(id)] != '\0' # its year

proc winnerOf(computer: Computer; name: string; year: int): string =
  ## Who won a competition in a year.
  let game = computer.memory.readGame
  for id, competition in game.competitions:
    if competition.name != name: continue
    for final in computer.newCompetitionArchive.readFinals(id):
      if final.year == year: return game.clubs[final.winner.get].englishLongName

proc lastSeasonOf(world: World; name: string): int =
  ## The latest year in the past of somebody.
  for id, player in world.game.players:
    if player.secondName == name: return world.playerAnnals[id].career[0].year

suite "bugs of a new game":
  test "are fixed":
    let player = createWithoutBugs({spain, portugal})
    check player.computer.memory.readGame.countNewManagers > 50
    check player.knowsPast("Juninho", "Atletico Madrid")
    check player.computer.winnerOf("Taça de Portugal", year = 1995) == "Sporting Lisbon"
    player.close
  test "are not made without the original either":
    let world = create(NewWorld(leagues: {italy}, random: Random(state: 1),
                                readOfficial: openOfficial(gameFolder)))
    check world.game.countNewManagers > 50
    for name in ["Stroppa", "Visentin", "Stewart"]: check world.lastSeasonOf(name) == 1996
    for annals in world.playerAnnals.items:
      for season in annals.career: check season.year in 1901 .. 1997
