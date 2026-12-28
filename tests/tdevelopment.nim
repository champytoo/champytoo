## How the port lets the players change at the end of a season, against the original's way.

import std/[options, os, random]
import host/[computer, layout, live_game, processor, stand_ins]
import original_saves/original_memory
import sim/games
import eventful_days, forgotten, new_starts, pairs, suites
from player import computer, newFolder, press

const
  endSeason = 0x46F38'u32
  playersDone = 0x47E55'u32 ## where it goes on with the managers and clubs
  leave = 0x484F5'u32
  (note, noted) = (0x4785F'u32, 0x47864'u32)
    ## Between these the original prints who retires, where nobody ever sees it.
  (playsEngland, playsScotland) = (0xA448FB'u32.listed, 0xA448FC'u32.listed)
  readClock = 0x1E368'u32
  looksAt = pausePlace + 0x7F0 ## how often somebody has looked at the clock
  secondsPerLook = 7919'i32
  readOn = 99
  mostPages = 300

proc prepare(player: player.Player) =
  ## Stop after the players: the rest is still the original's in both, and takes long. And let the
  ## time only go on when somebody looks at the clock. The random numbers depend on it after each
  ## list of names.
  player.computer.onReaching(playersDone, proc (computer: Computer) =
    computer.processor[eip] = leave.listed)
  player.computer.standInFor(readClock, proc (computer: Computer; registers: Registers): int32 =
    result = computer.memory.read(looksAt, int32) + secondsPerLook
    computer.memory.write(looksAt, result))

proc varyPlayers(memory: OriginalMemory) =
  ## Give many of them what is rare: short seasons, much or little talent, somebody who wants them.
  ## Some lead a team themselves, and people lead some teams.
  var random = initRand(12)
  let game = memory.readGame
  discard memory.letPeopleLead(game, random)
  for id, original in game.players:
    var player = original
    if random.rand(2) == 0:
      player.usualLevel = random.rand(-20 .. 180)
      player.settled = random.rand(8)
    if random.rand(4) == 0: player.born.year -= random.rand(15)
    if random.rand(3) == 0: player.transferStatus = TransferStatus(random.rand(5))
    if random.rand(9) == 0: player.endsCareer = true
    if random.rand(3) == 0:
      let games = random.rand(1 .. 30)
      player.domesticSeason.games = games
      player.domesticSeason.ratingSum = random.rand(5 * games .. 9 * games)
    memory.writePlayer(id, player)

proc varyScotland(memory: OriginalMemory) =
  ## The same in a game with the leagues of Scotland and not of England.
  memory.varyPlayers # with people who lead clubs of England
  memory.write(playsEngland, 0'u8)
  memory.write(playsScotland, 1'u8)

proc newSeasonEnd(path: string; vary: proc (memory: OriginalMemory)): Pair =
  result = newPair(path, vary)
  result.ignoresAnswers = true
  result.setForgotten
  for player in [result.original, result.port]: player.prepare
  result.original.computer.onReaching(note, proc (computer: Computer) =
    computer.processor[eip] = noted.listed)

proc compareWithNewStarts(path: string; vary: proc (memory: OriginalMemory)) =
  ## The same with pages, on some of which the port is interrupted.
  const pagesBetween = 25
  var pair = newSeasonEnd(path, vary)
  let snapshot = newFolder() / "snapshot"
  pair.begin(endSeason, noRegisters, "the end of the season")
  var pages = 0
  while true:
    inc pages
    if pages mod pagesBetween == 1:
      pair.startAgain(snapshot)
      pair.port.setForgotten
      pair.port.prepare
    pair.original.press(readOn)
    if pair.isOver(readOn): break
    pair.comparePages("page " & $pages)
  check pair.original.answer[].isSome
  check pages > pagesBetween
  pair.compareGames
  pair.close

proc compareSeasonEnd(path: string; vary: proc (memory: OriginalMemory)) =
  ## The part about players, with the news of those who have retired.
  let pair = newSeasonEnd(path, vary)
  var answer = pair.begin(endSeason, noRegisters, "the end of the season")
  var pages = 0
  while answer.isNone and pages < mostPages:
    inc pages
    answer = pair.press(readOn, "page " & $pages)
  check answer.isSome
  check pages > 0
  pair.settleMouse
  pair.compareEverything

suite "the end of a season for the players":
  test "is the original's for players of all kinds":
    compareSeasonEnd(findState("1998-06"), varyPlayers)
  test "is the same after new starts in the middle of the news":
    compareWithNewStarts(findState("1997-11"), varyScotland)
