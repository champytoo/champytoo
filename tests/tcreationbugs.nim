## What the original does wrongly when it creates a game, and the port does not.

import std/options
import host/[computer, disk, original_competition_archive, original_shelf]
import mode/[competition_info, game_shelf]
import original_saves/[game_reader, random_reader]
import sim/games except Player
import sim/[competition_past, teams]
import new_games, suites
from player import Player, close, computer, gameFolder, newPlayer, perform, start
import world/creation
from world/worlds import Random, World

proc createWithoutBugs(leagues: set[Country]): tuple[player: Player, random: Random] =
  ## Everything up to where the game begins, as a player gets it, and the luck that it began with.
  result.player = newPlayer()
  let computer = result.player.computer
  let shelf = computer.newShelf(keptBugs = {})
  result.player.start
  result.player.perform(proc () = computer.begin(shelf, leagues))
  result.random = computer.memory.readRandom
  result.player.perform(proc () =
    for step in loadCompetitions .. loadCommentary: shelf.load(SlotNumber(slot), step))

func countNewManagers(game: Game): int =
  ## Of clubs, not of countries.
  result = 0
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
  false

proc winnerOf(computer: Computer; name: string; year: int): string =
  ## Who won a competition in a year.
  let game = computer.memory.readGame
  for id, competition in game.competitions:
    if competition.name != name: continue
    for final in computer.newCompetitionArchive.readFinals(id):
      if final.year == year: return game.clubs[final.winner.get].englishLongName
  ""

proc lastSeasonOf(world: World; name: string): int =
  ## The latest year in the past of somebody.
  for id, player in world.game.players:
    if player.secondName == name: return world.playerAnnals[id].career[0].year
  0

suite "bugs of a new game":
  test "are fixed":
    let (player, random) = createWithoutBugs({spain, portugal})
    check player.computer.memory.readGame.countNewManagers > 50
    check player.knowsPast("Juninho", "Atletico Madrid")
    check player.computer.winnerOf("Taça de Portugal", year = 1995) == "Sporting Lisbon"
    player.begin(keptBugs = {})
    check player.findDifferentWorld({spain, portugal}, random, mistakes = {}) == ""
    player.close
  test "are not made without the original either":
    let world = create(NewWorld(leagues: {italy}, random: Random(state: 1),
                                readOfficial: openOfficial(gameFolder)))
    check world.game.countNewManagers > 50
    for name in ["Stroppa", "Visentin", "Stewart"]: check world.lastSeasonOf(name) == 1996
    for annals in world.playerAnnals.items:
      for season in annals.career: check season.year in 1901 .. 1997
