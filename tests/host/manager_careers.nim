## The careers of managers, in the file of a saved game that the original keeps them in.

import std/options
import io/[bytes, meanings]
import original_saves/[career_note_reader, original_memory, stored_games]
import sim/[career_notes, games, teams]
import computer, disk, live_game, processor, slot_storage, stand_ins

const
  noteInCareerAt* = 0x4EEC8'u32

proc open(computer: Computer; id: ManagerId; mode: OpenMode): DiskFile =
  ## The file with all careers, at the one of a manager.
  let name = managerHistories.nameIn(computer.memory.readSlot)
  let file = computer.disk.open(name, mode)
  if file.isNone: raise newException(IOError, "no careers of managers: " & name)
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

proc noteEnd*(computer: Computer; team: ClubId; hasResigned: bool) =
  ## A manager is about to go.
  computer.noteInCareer(team, if hasResigned: resigned else: dismissed, float(int(team)))

proc readCareer*(computer: Computer; id: ManagerId): seq[CareerNote] =
  ## All that is known about a manager, the latest first.
  let file = computer.open(id, reading)
  let career = file.read(careerSize)
  file.close
  computer.memory.readNotes(career)

proc noteCareers*(computer: Computer) =
  ## Take over writing notes from what is still the original's.
  computer.standInFor(noteInCareerAt, proc (computer: Computer; registers: Registers) =
    ## The team, the kind and the numbers are on the stack.
    let memory = computer.memory
    let stack = registers[esp]
    let team = ClubId(memory.read(stack + 4, int16))
    let event = memory.read(stack + 8, uint8).meaning(CareerEvent)
    let manager = memory.readClub(team).manager
    if manager.isNone: return
    var numbers: seq[float]
    for i in 0 ..< numberCounts[event]:
      numbers.add memory.read(stack + uint32(12 + numberSize * i), float64)
    computer.write(manager.get, team, event, numbers))
