## A new game beside the same one of the hosted game.

import std/os
import new_games, pairs, states, world_days
import host/[computer, fixes, live_random]
import io/official_files
import mode/game_shelf
import world/creation
import world/worlds except Player
from player import close, computer, gameFolder, newFolder

proc createDays*(leagues: set[Country]): WorldDays =
  ## A new game, created in the hosted game and beside it by a world alone.
  let pair = newStartingPair()
  let luck = pair.port.computer.memory.readRandom
  doAssert pair.findDifferenceInLoading(leagues, last = loadCommentary) == ""
  pair.port.begin(pageBugs)
  let path = newFolder() / "begun"
  pair.port.save(path)
  pair.close
  newWorldDays(path, created = create(NewWorld(
    leagues: leagues, random: luck, readOfficial: openOfficial(gameFolder),
    mistakes: allMistakes)))
