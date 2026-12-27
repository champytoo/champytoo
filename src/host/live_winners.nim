## Who has won a competition in the last years, in the original's memory.

import std/options
import ../sim/[competition_past, games]
import guest_memory, layout, live_game

const
  finalsAt = 0x5D4'u32
  mostFinals = 20
  finalSize = 8
  (hostAt, winnerAt, runnerUpAt, isSharedAt) = (1'u32, 3'u32, 5'u32, 7'u32)
  firstYear = 1900

func readFinal(memory: GuestMemory; start: Address): PastFinal =
  func readTeam(offset: uint32): Option[ClubId] =
    let number = memory.read(start + offset, int16)
    if number >= 0: some(ClubId(number)) else: none(ClubId)
  PastFinal(year: firstYear + int(memory.read(start, uint8)), host: readTeam(hostAt),
            winner: readTeam(winnerAt), runnerUp: readTeam(runnerUpAt),
            isShared: memory.read(start + isSharedAt, uint8) != 0)

func readFinals*(memory: GuestMemory; id: CompetitionId): seq[PastFinal] =
  ## The latest one first. A year of 0 ends the list.
  for i in 0 ..< mostFinals:
    let start = id.placeOf.address + finalsAt + uint32(i * finalSize)
    if memory.read(start, uint8) == 0: return
    result.add memory.readFinal(start)
