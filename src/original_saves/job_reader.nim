## What the original keeps about the jobs of managers besides the records of teams and people.

import ../sim/games
import ../sim/managers/job_market
import addresses, game_reader, original_memory
export JobAnswer

const
  answersAt = 2'u32 ## in the record of a person: two bytes for each team

func placeOf*(person: HumanId; team: ClubId; answer: JobAnswer): Address =
  person.placeOf.address + answersAt + Address(2 * int(team) + ord(answer))

func listPeople*(memory: OriginalMemory; team: ClubId; answer: JobAnswer): seq[HumanId] =
  ## Who has given this answer.
  result = @[]
  for id in memory.listHumans:
    if memory.read(id.placeOf(team, answer), uint8) != 0: result.add id
