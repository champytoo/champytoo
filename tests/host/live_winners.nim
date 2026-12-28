## How a competition gets its latest winner while the original runs.

import std/options
import mode/competition_office
import original_saves/[game_reader, original_memory, winner_reader]
import sim/[competition_past, games]
export winner_reader

const
  firstYear = 1900
  nobody = -1'i16

proc addFinal*(memory: OriginalMemory; id: CompetitionId; latest: PastFinal) =
  ## Put a final before all others, of which the oldest is forgotten.
  let start = id.placeOf.address + finalsAt
  memory.writeBytes(start + finalSize, memory.readBytes(start, (mostFinals - 1) * finalSize))
  memory.write(start, uint8(latest.year - firstYear))
  for (offset, team) in [(hostAt, latest.host), (winnerAt, latest.winner),
                         (runnerUpAt, latest.runnerUp)]:
    memory.write(start + offset, if team.isSome: int16(team.get) else: nobody)
  memory.write(start + isSharedAt, uint8(latest.isShared))
