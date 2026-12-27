## How the port lets the players change at the end of a season, against the original's way.

import std/[options, os, random]
import host/[computer, guest_memory, layout, live_game, processor]
import sim/games
import forgotten, pairs, states, suites
from player import computer

const
  endSeason = 0x46F38'u32
  playersDone = 0x47E55'u32 ## where it goes on with the managers and clubs
  leave = 0x484F5'u32

proc stopAfterPlayers(pair: Pair) =
  ## The rest is still the original's in both, and takes long.
  for player in [pair.original, pair.port]:
    player.computer.onReaching(playersDone, proc (computer: Computer) =
      computer.processor[eip] = leave.listed)

proc varyPlayers(memory: GuestMemory) =
  ## Give many of them what is rare: short seasons, much or little talent, somebody who wants them.
  var random = initRand(12)
  for id, original in memory.readGame.players:
    var player = original
    if random.rand(2) == 0:
      player.usualLevel = random.rand(-20 .. 180)
      player.settled = random.rand(8)
    if random.rand(4) == 0: player.born.year -= random.rand(15)
    if random.rand(3) == 0: player.transferStatus = TransferStatus(random.rand(5))
    if random.rand(5) == 0: player.suitors = random.rand(2)
    if random.rand(9) == 0: player.endsCareer = true
    if random.rand(3) == 0:
      let games = random.rand(1 .. 30)
      player.domesticSeason.games = games
      player.domesticSeason.ratingSum = random.rand(5 * games .. 9 * games)
    memory.writePlayer(id, player)

proc compareSeasonEnd(path: string; vary: proc (memory: GuestMemory) = nil) =
  ## The part about players, with the news of those who have retired.
  var pair = newPair(path, vary)
  pair.ignoresAnswers = true
  pair.setForgotten
  pair.stopAfterPlayers
  # No page may stop it, or the rest would not be compared.
  check pair.begin(endSeason, noRegisters, "the end of the season").isSome
  pair.compareEverything

proc findState(month: string): string =
  let path = seasonFolder / month
  if fileExists(path): path else: mainMenu.makePath

suite "the end of a season for the players":
  test "is the original's after a season":
    compareSeasonEnd(findState("1998-06"))
  test "is the original's for players of all kinds":
    compareSeasonEnd(findState("1997-11"), varyPlayers)
