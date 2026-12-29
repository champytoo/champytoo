## The jobs of managers while the original runs: who applies, and what boards expect.

import original_saves/[game_reader, history_reader, original_memory, world_reader]
import sim/games
import sim/managers/job_market

export world_reader, history_reader

proc noteAnswer*(memory: OriginalMemory; person: HumanId; team: ClubId; answer: JobAnswer) =
  memory.write(person.placeOf(team, answer), 1'u8)

proc forgetAnswers*(memory: OriginalMemory; team: ClubId) =
  ## The job is taken.
  for id in memory.listHumans:
    for answer in JobAnswer: memory.write(id.placeOf(team, answer), 0'u8)

proc writeExpectedPlace*(memory: OriginalMemory; club: ClubId; division: CompetitionId;
                         place: int) =
  memory.write(club.placeOf.address + expectedPlacesAt + Address(division), int8(place))
