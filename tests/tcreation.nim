## A new game as the port creates it from the official files, against one that the original has
## created by itself.

import host/[computer, hosted_world]
import differences, lone_days, new_worlds, pairs, suites
import sim/games except Player
from player import close, computer
from states import restoreFrom

const newGames = [
  NewGame(leagues: {england, italy, spain}, luck: usualLuck),
  NewGame(leagues: {scotland, germany, france}, luck: usualLuck),
  NewGame(leagues: {netherlands, belgium, portugal}, luck: usualLuck),
  NewGame(leagues: {england, germany}, luck: usualLuck, keepsSome: true),
  # Here somebody without a club becomes as good as an injured player was.
  NewGame(leagues: {england, germany, italy}, luck: usualLuck, keepsSome: true)]

proc findDifference(game: NewGame): string =
  ## What is not the same in the two, or "".
  let own = game.create
  let player = restoreFrom(game.makePath, originalOnly)
  player.computer.memory.forgetUnread(own)
  own.takeNameOrder(player.computer.memory)
  let hosted = player.computer.readWorld
  player.close
  hosted.plan = own.plan # What comes next is only decided after this.
  for world in [hosted, own]: world.putInOrder
  findDifference(hosted, own)

suite "the creation of a game":
  for game in newGames:
    test "is the original's with " & $game.leagues: check findDifference(game) == ""
