## What the original gets wrong about what players ask for, and the port does not. There is no
## original behind this game.
##
## Needs nothing of the original.

import std/options
import sim/players
import sim/transfers/[market, wages]
import invented_worlds, suites

const nobody = Player(reputation: -1, level: 20, potential: 60, settled: 0)

proc openMarketOf(world: World; kept: set[Bug] = {}): Market =
  openMarket(world.game, nil, kept)

suite "bugs of what players ask for":
  let world = newInventedWorld()
  let buyer = world.clubsOf(englishPremier)[0]
  template player: untyped = world.game.players[PlayerId(0)]
  proc join(member: Player; age: int) =
    ## Put a player without a club into the game.
    player = member
    player.club = world.game.freeTransfer
    player.born = Date(year: world.game.today.get.year - age, month: 1, day: 1)

  test "are fixed: a nobody does not ask for the wage of a star":
    join(nobody, age = 28)
    let wage = world.openMarketOf().demandWage(PlayerId(0), buyer)
    let starWage = world.openMarketOf({overflowingDemands}).demandWage(PlayerId(0), buyer)
    player.reputation = 0
    check wage == world.openMarketOf({overflowingDemands}).demandWage(PlayerId(0), buyer)
    check starWage > 10 * wage

  test "are fixed: whoever can only get worse does not ask for a long contract":
    join(Player(level: 150, potential: 10), age = 17)
    let fixed = world.openMarketOf()
    let kept = world.openMarketOf({overflowingDemands})
    check fixed.countYears(player, forLong, extraYears = 3) == 1
    check kept.countYears(player, forLong, extraYears = 3) > 1
