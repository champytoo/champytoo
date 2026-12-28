## What the original keeps about the jobs of managers besides the records of teams and people.

import ../sim/[games, job_market]
import guest_memory, layout, live_game
export JobAnswer

const
  answersAt = 2'u32 ## in the record of a person: two bytes for each team
  expectedPlacesAt = 0xA6'u32 ## in the record of a club: a byte for each competition
  dayCountAt = 0xA3AF7A'u32.listed

func placeOf(person: HumanId; team: ClubId; answer: JobAnswer): Address =
  person.placeOf.address + answersAt + Address(2 * int(team) + ord(answer))

func listPeople*(memory: GuestMemory; team: ClubId; answer: JobAnswer): seq[HumanId] =
  ## Who has given this answer.
  result = @[]
  for id in memory.listHumans:
    if memory.read(id.placeOf(team, answer), uint8) != 0: result.add id

proc noteAnswer*(memory: GuestMemory; person: HumanId; team: ClubId; answer: JobAnswer) =
  memory.write(person.placeOf(team, answer), 1'u8)

proc forgetAnswers*(memory: GuestMemory; team: ClubId) =
  ## The job is taken.
  for id in memory.listHumans:
    for answer in JobAnswer: memory.write(id.placeOf(team, answer), 0'u8)

func placeOf(club: ClubId; division: CompetitionId): Address =
  club.placeOf.address + expectedPlacesAt + Address(division)

func readExpectedPlace*(memory: GuestMemory; club: ClubId; division: CompetitionId): int =
  ## The place in the table that the board of a club expects.
  int(memory.read(club.placeOf(division), int8))

proc writeExpectedPlace*(memory: GuestMemory; club: ClubId; division: CompetitionId; place: int) =
  memory.write(club.placeOf(division), int8(place))

func readDayCount*(memory: GuestMemory): int = int(memory.read(dayCountAt, int16))
  ## How many days have gone by since the game began.
