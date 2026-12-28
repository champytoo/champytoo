## A new game beside the same one of the hosted game.

import std/[options, os]
import new_games, pairs, states, world_days
import host/[computer]
import io/official_files
import mode/game_shelf
import original_saves/live_random
import sim/bugs
import world/creation
import world/worlds except Player
from player import close, computer, gameFolder, newFolder

proc createDays*(leagues: set[Country]; luck = none(Random)): WorldDays =
  ## A new game, created in the hosted game and beside it by a world alone.
  let pair = newStartingPair()
  if luck.isSome:
    for player in [pair.original, pair.port]: player.computer.memory.writeRandom(luck.get)
  let luck = pair.port.computer.memory.readRandom
  doAssert pair.findDifferenceInLoading(leagues, last = loadCommentary) == ""
  pair.port.begin(pageBugs)
  let path = newFolder() / "begun"
  pair.port.save(path)
  pair.close
  newWorldDays(path, created = create(NewWorld(
    leagues: leagues, random: luck, readOfficial: openOfficial(gameFolder),
    mistakes: allMistakes)))
