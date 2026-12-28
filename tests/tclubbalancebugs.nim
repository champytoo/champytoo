## What the original gets wrong when players, managers and clubs choose each other, and the port
## does not. There is no original behind these games.
##
## Needs nothing of the original.

import std/options
import sim/[bugs, complaints, market]
import world/worlds
import made_up_contests, suites

proc countLeftOut(suitors: int; kept: set[Bug]): int =
  ## How many players want to play more, if so many other clubs want each of them?
  let world = newWorld()
  world.game.today = some(Date(year: 1998, month: 2, day: 1)) # nobody complains in the first weeks
  for player in world.game.players.items.mitems:
    player.suitors = suitors
    player.level = 1 # so that nobody thinks that he is too good for his club
  var market = openMarket(world.game, nil, kept)
  var random = Random(state: 1)
  result = 0
  for id, player in market.game.players:
    if player.club.isSome and market[player.club.get].isReal and
        market.findComplaint(id, random) == some(wantsToPlay): inc result

suite "the balance between clubs and people":
  test "makes a player whom others want less patient":
    const many = 3
    check countLeftOut(many, {}) > countLeftOut(0, {})
    check countLeftOut(many, {reversedPatience}) < countLeftOut(0, {reversedPatience})
