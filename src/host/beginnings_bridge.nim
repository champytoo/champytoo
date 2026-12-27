## What a player is like when he comes into the game, in the place of the original's routine.

import std/options
import ../sim/[beginnings, games, impression, injuring, profiles, random]
import completion_bridge, computer, guest_memory, injuries_bridge, live_game, live_random,
    partial_game, processor, stand_ins

const
  beginAt* = 0x4AD28'u32
  releaseAt = 0x88528'u32

type Beginning* = object
  ## What else happens when a player comes into the game.
  exchange*: Option[Exchange] ## of what he can do, with somebody else
  wayOut*: Option[ClubId] ## where he belongs if he has no club

proc refreshFor(partial: PartialGame; memory: GuestMemory; id: PlayerId): Player =
  ## All that has to be known about a player who comes, with his names.
  partial.refreshFacts
  result = memory.readPlayer(id)
  let club = result.club.get
  partial.refresh(club)
  partial.refreshLeader(club)
  for nation in [result.nation, partial.game.clubs[club].nation]:
    if nation.isSome: partial.refresh(nation.get)

proc begin*(memory: GuestMemory; game: Game; id: PlayerId; somebody: Player; others: Others;
            isNewcomer, forgetsPrime: bool; random: var Random): Beginning =
  ## Store what a player is like. `forgetsPrime` leaves out the age of those in their best years, as
  ## the original does.
  var player = somebody
  game.beginLevels(player, isNewcomer, random)
  player.level = game.seemingLevel(player, forgetsPrime)
  game.beginCondition(player, isNewcomer, random)
  result.exchange = game.beginHealth(id, player, others, random)
  if result.exchange.isSome: memory.write(result.exchange.get)
  let habits = game.beginForm(player, random)
  memory.writePlayer(id, player)
  memory.writeHabits(id, habits)
  result.wayOut = game.findWayOut(player)

proc leave*(computer: Computer; id: PlayerId; wayOut: ClubId) =
  ## Let a player be without a club.
  computer.call(releaseAt, {eax: int(id), edx: int(wayOut)})

proc beginPlayers*(computer: Computer; forgetsPrime: bool) =
  ## Take over from now on. `eax` is the player; `edx` says if he comes for somebody who retired.
  let partial = computer.memory.newPartialGame
  let memory = computer.memory
  computer.standInFor(beginAt, proc (computer: Computer; registers: Registers): int32 =
    let id = PlayerId(registers.readShort(eax))
    let player = partial.refreshFor(memory, id)
    var random = memory.readRandom
    let beginning = memory.begin(partial.game, id, player, memory.readOthers,
                                 isNewcomer = (registers[edx] and 0xFF) != 0, forgetsPrime, random)
    memory.writeRandom(random)
    if beginning.wayOut.isSome: computer.leave(id, beginning.wayOut.get))
