## A new game as the port creates it from the official files, against the original's own way after
## each step, and once more without the original.

import original_saves/random_reader
import sim/[bugs, games]
import host/[computer]
import mode/game_shelf
import new_games, pairs, suites
from player import computer

const leaguesOfGames = [{england, italy, spain}, {scotland, germany, france},
                        {netherlands, belgium, portugal}]

proc findDifference(leagues: set[Country]): string =
  ## What differs first when a game is loaded, or then when the port begins it, or "".
  let pair = newStartingPair()
  defer: pair.close
  let random = pair.port.computer.memory.readRandom
  result = pair.findDifferenceInLoading(leagues, last = loadCommentary)
  if result != "": return
  pair.port.begin(pageBugs)
  result = pair.port.findDifferentWorld(leagues, random)

suite "the creation of a game":
  for leagues in leaguesOfGames:
    test "is loaded as by the original with " & $leagues:
      check findDifference(leagues) == ""
