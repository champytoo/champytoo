## Whether players are there for a match, in the place of the original's routines.

import std/options
import sim/games
import sim/teams/availability
import computer, live_permits, processor, stand_ins

const
  isAwayAt = 0x67D98'u32
  findCupBarAt = 0x67B28'u32
  findBanAt = 0x67A68'u32
  (cupTiedAnswer, justMovedAnswer) = (1'i32, 2'i32)
  noCompetition = -1

func readCompetition(registers: Registers; register: Register): int =
  int(cast[int8](registers[register] and 0xFF))

proc permitPlayers*(computer: Computer) =
  ## Take over from now on. `eax` is the player.
  let permits = newPermits(computer.memory)
  template player: PlayerId = PlayerId(registers.readShort(eax))
  computer.standInFor(isAwayAt, proc (computer: Computer; registers: Registers): int32 =
    int32(permits.isAwayWithCountry(player)))
  computer.standInFor(findCupBarAt, proc (computer: Computer; registers: Registers): int32 =
    let competition = CompetitionId(registers.readCompetition(ebx))
    let bar = permits.findCupBar(player, ClubId(registers.readShort(edx)), competition)
    if bar == some(cupTied): cupTiedAnswer
    elif bar == some(justMoved): justMovedAnswer
    else: 0'i32)
  computer.standInFor(findBanAt, proc (computer: Computer; registers: Registers): int32 =
    let number = registers.readCompetition(edx)
    let competition = if number == noCompetition: none(CompetitionId)
                      else: some(CompetitionId(number))
    int32(ord(permits.findBan(player, competition))))
