## The careers of managers, in the file of a saved game that the original keeps them in.
##
## Each manager has room for the same number of notes, the latest first. A note is about a team, and
## what its numbers mean depends on its kind.

import std/[options, strutils]
import ../io/[bytes, texts]
import ../sim/[career_notes, careers, games, teams, transfers]
import computer, disk, guest_memory, layout, live_game, live_names, processor,
    stand_ins

const
  noteInCareerAt* = 0x4EEC8'u32
  folderAt = 0x8BC578'u32.listed
  endingAt = 0xA06EE4'u32.listed
  noteCount = 500
  noteSize = 0x57
  careerSize = noteCount * noteSize
  # Where things are in a note: when it was made, and then its numbers.
  (kindAt, seasonAt, dayAt, monthAt, yearAt, numbersAt) = (2, 3, 4, 5, 6, 7)
  numberSize = 8
  numberCounts: array[CareerEvent, int] = [2, 1, 1, 2, 2, 1, 9, 1, 1, 7, 7, 7, 7, 1, 1, 1, 1]
  firstYear = 1900
  # A team does not forget for so many seasons, less the better known the manager is.
  (longestGrudge, forgiven, forgivenFor) = (30, 2, 15)

proc open(computer: Computer; id: ManagerId; mode: OpenMode): DiskFile =
  ## The file with all careers, at the one of a manager.
  let memory = computer.memory
  let path = "$1\\mghist$2.$3" % [memory.readText(folderAt), $memory.readSlot,
                                  memory.readText(endingAt)]
  let file = computer.disk.open(path, mode)
  if file.isNone: raise newException(IOError, "no careers of managers: " & path)
  result = file.get
  discard result.seek(int(id) * careerSize, fromStart)

proc write(computer: Computer; id: ManagerId; team: ClubId; event: CareerEvent;
           numbers: seq[float]) =
  ## Put a note before all others. The oldest is lost.
  var game: Game
  computer.memory.readFacts(game)
  let today = game.today.get
  let file = computer.open(id, changing)
  var career = file.read(careerSize)
  career = career[0 ..< noteSize] & career[0 ..< careerSize - noteSize]
  career.write(0, int16(team))
  for (place, number) in {kindAt: ord(event), seasonAt: game.seasonsBegun, dayAt: today.day,
                          monthAt: today.month, yearAt: today.year - firstYear}:
    career.write(place, uint8(number))
  for i, number in numbers: career.write(numbersAt + i * numberSize, float64(number))
  discard file.seek(int(id) * careerSize, fromStart)
  file.write(career)
  file.close

proc noteInCareer*(computer: Computer; team: ClubId; event: CareerEvent; numbers: varargs[float]) =
  ## Note something about whoever manages a team now, if anybody does.
  let manager = computer.memory.readClub(team).manager
  if manager.isSome: computer.write(manager.get, team, event, @numbers)

proc noteStart*(computer: Computer; team: ClubId) =
  ## A manager has begun at a team.
  let club = computer.memory.readClub(team)
  let division = if club.isNational or club.division.isNone: -1 else: int(club.division.get)
  computer.noteInCareer(team, tookOver, float(int(team)), float(division))

proc noteEnd*(computer: Computer; team: ClubId; change: range[resigned .. dismissed]) =
  ## A manager is about to go.
  computer.noteInCareer(team, change, float(int(team)))

func optional[Id: AnyId](number: int; T: typedesc[Id]): Option[Id] =
  if number >= 0: some(Id(number)) else: none(Id)

func readDeal(memory: GuestMemory; numbers: seq[float]): Deal =
  ## The names of the player are kept by their numbers.
  func name(number: float): string = memory.readText(memory.readNameText(int(number))).decode
  Deal(firstName: numbers[0].name, secondName: numbers[1].name, club: ClubId(int(numbers[2])),
       arrival: Arrival(kind: TransferKind(int(numbers[3])), fee: numbers[4],
                        isByTribunal: numbers[5] != 0, exchanges: int(numbers[6])))

func readNote(memory: GuestMemory; note: string): CareerNote =
  template part(place: int): int = int(note.read(place, uint8))
  result = CareerNote(team: optional(int(note.read(0, int16)), ClubId), season: part(seasonAt),
                      date: Date(day: part(dayAt), month: part(monthAt),
                                 year: firstYear + part(yearAt)),
                      event: CareerEvent(part(kindAt)))
  var numbers: seq[float]
  for i in 0 ..< numberCounts[result.event]:
    numbers.add note.read(numbersAt + i * numberSize, float64)
  case result.event
  of tookOver: result.competition = optional(int(numbers[1]), CompetitionId)
  of reachedRound, leftCup, finishedLeague:
    result.competition = some(CompetitionId(int(numbers[0])))
    result.number = int(numbers[1])
  of wonCompetition, wasPromoted, wasRelegated, managerOfTheMonth, managerOfTheYear:
    result.competition = some(CompetitionId(int(numbers[0])))
  of soldPlayer, signedPlayer: result.deal = memory.readDeal(numbers)
  of earnedPoints: result.number = int(numbers[0])
  of resigned, dismissed, unusedEvent, secondUnusedEvent, thirdUnusedEvent: discard

proc readCareer*(computer: Computer; id: ManagerId): seq[CareerNote] =
  ## All that is known about a manager, the latest first.
  let file = computer.open(id, reading)
  let career = file.read(careerSize)
  file.close
  for start in countup(0, careerSize - noteSize, noteSize):
    if career.read(start + seasonAt, uint8) != 0:
      result.add computer.memory.readNote(career[start ..< start + noteSize])

proc hasLeftLately*(computer: Computer; id: ManagerId; reputation, seasonsBegun: int;
                    team: ClubId): bool =
  ## Did a manager lose or give up the job at a team, and did not enough time go by since then?
  let file = computer.open(id, reading)
  let career = file.read(careerSize)
  file.close
  let grudge = longestGrudge - reputation * forgiven div forgivenFor
  for start in countup(0, careerSize - noteSize, noteSize):
    if career.read(start + seasonAt, uint8) == 0: continue
    if int(career.read(start + kindAt, uint8)) in {ord(resigned), ord(dismissed)} and
        career.read(start + numbersAt, float64) == float(int(team)) and
        seasonsBegun - int(career.read(start + seasonAt, int8)) < grudge: return true

proc noteCareers*(computer: Computer) =
  ## Take over writing notes from what is still the original's.
  computer.standInFor(noteInCareerAt, proc (computer: Computer; registers: Registers): int32 =
    ## The team, the kind and the numbers are on the stack.
    let memory = computer.memory
    let stack = registers[esp]
    let team = ClubId(memory.read(stack + 4, int16))
    let event = CareerEvent(memory.read(stack + 8, uint8))
    let manager = memory.readClub(team).manager
    if manager.isNone: return
    var numbers: seq[float]
    for i in 0 ..< numberCounts[event]:
      numbers.add memory.read(stack + uint32(12 + numberSize * i), float64)
    computer.write(manager.get, team, event, numbers))
