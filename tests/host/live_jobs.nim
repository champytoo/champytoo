## The jobs of managers while the original runs: who applies, and what boards expect.

import original_saves/[addresses, game_reader, job_reader, original_memory, season_reader]
import sim/[games, job_market]
export job_reader, season_reader

const
  dayCountAt = 0xA3AF7A'u32.listed

proc noteAnswer*(memory: OriginalMemory; person: HumanId; team: ClubId; answer: JobAnswer) =
  memory.write(person.placeOf(team, answer), 1'u8)

proc forgetAnswers*(memory: OriginalMemory; team: ClubId) =
  ## The job is taken.
  for id in memory.listHumans:
    for answer in JobAnswer: memory.write(id.placeOf(team, answer), 0'u8)

proc writeExpectedPlace*(memory: OriginalMemory; club: ClubId; division: CompetitionId;
                         place: int) =
  memory.write(club.placeOf.address + expectedPlacesAt + Address(division), int8(place))

func readDayCount*(memory: OriginalMemory): int = int(memory.read(dayCountAt, int16))
  ## How many days have gone by since the game began.
