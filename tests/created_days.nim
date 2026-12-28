## A new game beside the same one of the hosted game.

import std/[options, os]
import lone_days, new_games, pairs, states, world_days
import host/[computer, first_competitions_bridge, live_random]
import io/official_files
import mode/game_shelf
import sim/bugs
import world/creation
import world/worlds except Player
from invented/invented_game import isInvented
from player import close, computer, gameFolder, newFolder

proc createDays*(leagues: set[Country]; luck = none(Random)): WorldDays =
  ## A new game, created in the hosted game and beside it by a world alone.
  let pair = newStartingPair()
  if luck.isSome:
    for player in [pair.original, pair.port]: player.computer.memory.writeRandom(luck.get)
  let luck = pair.port.computer.memory.readRandom
  doAssert pair.findDifferenceInLoading(leagues, last = loadCommentary) == ""
  let world = create(NewWorld(leagues: leagues, random: luck, mistakes: allMistakes,
                              readOfficial: openOfficial(gameFolder)))
  if gameFolder.isInvented: # The port lets others have won the last cups if nobody has.
    for id, campaign in world.campaigns:
      if campaign.finals.len > 0 and campaign.finals[0].winner.isSome:
        pair.port.computer.memory.writeLastFinal(id, campaign.finals[0])
  pair.port.begin(pageBugs)
  let path = newFolder() / "begun"
  pair.port.save(path)
  pair.close
  newWorldDays(path, created = world)
