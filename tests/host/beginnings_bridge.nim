## What a player is like when he comes into the game, in the place of the original's routine.

import std/options
import original_saves/original_memory
import sim/[games, random]
import sim/start/[beginnings, profiles]
import completion_bridge, computer, injuries_bridge, live_game, live_moves, live_random,
    partial_game, processor, stand_ins

const beginAt* = 0x4AD28'u32

proc refreshFor(partial: PartialGame; memory: OriginalMemory; id: PlayerId): Player =
  ## All that has to be known about a player who comes, with his names.
  partial.refreshFacts
  result = memory.readPlayer(id)
  let club = result.club.get
  partial.refresh(club)
  partial.refreshLeader(club)
  for nation in [result.nation, partial.game.clubs[club].nation]:
    if nation.isSome: partial.refresh(nation.get)

proc begin*(memory: OriginalMemory; game: Game; id: PlayerId; somebody: Player; others: Others;
            isNewcomer: bool; misjudged: set[Misjudgement]; random: var Random): Beginning =
  ## Store what a player is like. What is `misjudged` stays wrong.
  var player = somebody
  result = game.begin(id, player, others, isNewcomer, misjudged, random)
  if result.exchange.isSome: memory.write(result.exchange.get)
  memory.writePlayer(id, player)
  memory.writeHabits(id, result.habits)

proc beginPlayer*(live: LiveMarket; partial: PartialGame; id: PlayerId;
                  isNewcomer: bool; misjudged: set[Misjudgement]) =
  ## Decide what a player is like now. A newcomer comes for somebody who retired.
  let memory = live.computer.memory
  let player = partial.refreshFor(memory, id)
  var random = memory.readRandom
  let beginning = memory.begin(partial.game, id, player, memory.readOthers, isNewcomer,
                               misjudged, random)
  memory.writeRandom(random)
  if beginning.wayOut.isSome: live.release(id, beginning.wayOut.get)

proc beginPlayers*(live: LiveMarket; misjudged: set[Misjudgement]) =
  ## Take over from now on. `eax` is the player; `edx` says if he comes for somebody who retired.
  let partial = live.computer.memory.newPartialGame
  live.computer.standInFor(beginAt, proc (computer: Computer; registers: Registers) =
    live.beginPlayer(partial, PlayerId(registers.readShort(eax)),
                     isNewcomer = (registers[edx] and 0xFF) != 0, misjudged))
