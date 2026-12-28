## What a competition has for its winners, and who they were in the last years.

import std/options
import ../mode/competition_office
import ../sim/[competition_past, games]
import guest_memory, layout, live_game

const
  photoAt = 0x10'u32 ## the name of a file
  (perPointAt, forWinnerAt) = (0x28'u32, 0x38'u32)
  finalsAt = 0x5D4'u32
  mostFinals = 20
  finalSize = 8
  (hostAt, winnerAt, runnerUpAt, isSharedAt) = (1'u32, 3'u32, 5'u32, 7'u32)
  firstYear = 1900
  nobody = -1'i16

func readRewards*(memory: GuestMemory; id: CompetitionId): Rewards =
  let start = id.placeOf.address
  Rewards(photo: memory.readText(start + photoAt),
          perPoint: memory.read(start + perPointAt, float64),
          forWinner: memory.read(start + forWinnerAt, float64))

func readFinal(memory: GuestMemory; start: Address): PastFinal =
  func readTeam(offset: uint32; first = 0): Option[ClubId] =
    let number = memory.read(start + offset, int16)
    if number >= first: some(ClubId(number)) else: none(ClubId)
  # The first club is no real one: it stands for the host where there was no final.
  PastFinal(year: firstYear + int(memory.read(start, uint8)), host: readTeam(hostAt, first = 1),
            winner: readTeam(winnerAt), runnerUp: readTeam(runnerUpAt),
            isShared: memory.read(start + isSharedAt, uint8) != 0)

func readFinals*(memory: GuestMemory; id: CompetitionId): seq[PastFinal] =
  ## The latest one first. A year of 0 ends the list.
  result = @[]
  for i in 0 ..< mostFinals:
    let start = id.placeOf.address + finalsAt + uint32(i * finalSize)
    if memory.read(start, uint8) == 0: return
    result.add memory.readFinal(start)

proc addFinal*(memory: GuestMemory; id: CompetitionId; latest: PastFinal) =
  ## Put a final before all others, of which the oldest is forgotten.
  let start = id.placeOf.address + finalsAt
  memory.writeBytes(start + finalSize, memory.readBytes(start, (mostFinals - 1) * finalSize))
  memory.write(start, uint8(latest.year - firstYear))
  for (offset, team) in [(hostAt, latest.host), (winnerAt, latest.winner),
                         (runnerUpAt, latest.runnerUp)]:
    memory.write(start + offset, if team.isSome: int16(team.get) else: nobody)
  memory.write(start + isSharedAt, uint8(latest.isShared))
