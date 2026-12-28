## What the original gets wrong about what players ask for, and the port does not. There is no
## original behind this game.

import std/options
import io/official_files
import sim/[market, players, wages]
import world/[creation, worlds]
import suites
from player import gameFolder

const
  arsenal = ClubId(592)
  nobody = Player(reputation: -1, level: 20, potential: 60, settled: 0)

proc openMarketOf(world: World; overflowsDemands: bool): Market =
  openMarket(world.game, nil, overflowsDemands)

proc newWorld(): World =
  create(NewWorld(leagues: {england}, random: Random(state: 1997),
                  readOfficial: openOfficial(gameFolder)))

suite "bugs of what players ask for":
  let world = newWorld()
  template player: untyped = world.game.players[PlayerId(0)]
  proc join(member: Player; age: int) =
    ## Put a player without a club into the game.
    player = member
    player.club = world.game.freeTransfer
    player.born = Date(year: world.game.today.get.year - age, month: 1, day: 1)

  test "are fixed: a nobody does not ask for the wage of a star":
    join(nobody, age = 28)
    let wage = world.openMarketOf(overflowsDemands = false).demandWage(PlayerId(0), arsenal)
    let starWage = world.openMarketOf(overflowsDemands = true).demandWage(PlayerId(0), arsenal)
    player.reputation = 0
    check wage == world.openMarketOf(overflowsDemands = true).demandWage(PlayerId(0), arsenal)
    check starWage > 10 * wage

  test "are fixed: whoever can only get worse does not ask for a long contract":
    join(Player(level: 150, potential: 10), age = 17)
    let fixed = world.openMarketOf(overflowsDemands = false)
    let kept = world.openMarketOf(overflowsDemands = true)
    check fixed.countYears(player, forLong, extraYears = 3) == 1
    check kept.countYears(player, forLong, extraYears = 3) > 1
