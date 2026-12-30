## What the original keeps in files, also while a game is running.

import std/options
import computer, devices, live_competitions, live_game, processor
import io/[bytes, hall_of_fame_file, records, texts]
import original_saves/[game_reader, history_reader, original_folder, original_memory, stored_games,
                       world_reader]
import play/managers/manager_pages
import sim/[bugs, games, lists]
import sim/managers/[career_notes, manager_tables]
import sim/matches/contests
import ui/[display, menus]
import world/worlds
from addresses import careerAt, loadCareerAt, saveCareerAt

export HistoryFile, historySizes

# --- Slot storage ---
# The files of the original's saved games, in the folder that it writes to.

func nameIn*(file: HistoryFile; slot: int; program = sixteenMegabytes): string =
  ($file).nameIn(slot, program)

func listStoredFiles*(): seq[string] =
  ## The files without those with the past, which are changed while the game goes on.
  result = @[]
  for file in namesFile & otherFiles: result.add file.name

func addText(data: var string; text: string) =
  ## A text after its length.
  var length = newString(sizeof(int16))
  length.write(0, int16(text.len))
  data.add length & text

proc toFile(memory: OriginalMemory; parts: seq[StoredPart]): string =
  result = ""
  for part in parts:
    var start = part.start
    var count = 1
    if part.countSize > 0:
      count = int(memory.read(part.count, uint16)) # there are never more names than that
      result.add memory.readBytes(part.count, part.countSize)
    for _ in 1 .. count:
      for offset in part.texts:
        result.addText memory.readText(memory.read(start + Address(offset), Address))
      for offset in part.innerTexts: result.addText memory.readText(start + Address(offset))
      result.add memory.readBytes(start, part.size)
      start += Address(part.size)

proc store(memory: OriginalMemory; write: proc (file, contents: string) {.gcsafe.}) =
  ## Hand out what is to be written to each of these files.
  for file in namesFile & otherFiles: write(file.name, memory.toFile(file.parts))

proc saveSlot*(computer: Computer; slot: int) =
  ## Write all files but those with the past, which are changed while the game goes on.
  computer.memory.store(proc (file, contents: string) =
    computer.disk.replaceWritten(file.nameIn(slot), contents))

# --- Slot index ---
# The names of the slots, which are in a file that belongs to no game.

const
  slotNamesFile = "gamess16.idx"
  slotNamesAt = 0x8BC770'u32.listed

func nameAt(slot: int): Address = slotNamesAt + Address((slot - 1) * slotNameSize)

proc readSlotName*(memory: OriginalMemory; slot: int): string =
  memory.readText(nameAt(slot)).decode

proc writeSlotName*(memory: OriginalMemory; slot: SlotNumber; name: string) =
  memory.writeBytes(nameAt(slot), name.encode & "\0")

proc saveSlotNames*(computer: Computer) =
  const size = slotNameSize * slotsPerPage
  computer.disk.replaceWritten(slotNamesFile, computer.memory.readBytes(slotNamesAt, size))

# --- History files ---
# The files with the past of everybody, and the reports of matches. The original has one item at a
# time in memory.

const
  places: array[HistoryFile, Address] = [matchAt, 0xA433C8'u32.listed, careerAt,
                                        0x9FAD40'u32.listed]
  loadRoutines: array[HistoryFile, Address] = [0x3BDF4'u32, 0x3BF80, loadCareerAt, 0x3C804]
  saveRoutines: array[HistoryFile, Address] = [0x3BE70'u32, 0x3BFFC, saveCareerAt, 0x3C880]

proc openItem(computer: Computer; file: HistoryFile; registers: Registers): DiskFile =
  ## The file at the place of an item. `eax` is the slot, `edx` the number of the item.
  result = computer.disk.open(file.nameIn(int(registers[eax] and 0xFF)), changing).get
  discard result.seek(registers.readShort(edx) * historySizes[file].size, fromStart)

proc keepHistory(computer: Computer; file: HistoryFile) =
  let (place, size) = (places[file], historySizes[file].size)
  computer.standInFor(loadRoutines[file], proc (computer: Computer; registers: Registers) =
    let stored = computer.openItem(file, registers)
    computer.memory.writeBytes(place, stored.read(size))
    stored.close)
  computer.standInFor(saveRoutines[file], proc (computer: Computer; registers: Registers) =
    let stored = computer.openItem(file, registers)
    stored.write(computer.memory.readBytes(place, size))
    stored.close)

proc keepHistories*(computer: Computer) =
  ## Load and save what somebody did from now on.
  for file in HistoryFile: computer.keepHistory(file)

# --- Best managers ---
# The original's hall of fame.

const
  start = 0x1CF4E8'u32.listed
  tableSize = 0x1338

proc readBestManagers*(memory: OriginalMemory): seq[BestManager] =
  ## Those who are in it, the best first.
  memory.readBytes(start, tableSize).readBestManagers

# --- Manager careers ---
# The careers of managers, in the file of a saved game that the original keeps them in.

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

# --- Manager career bridge ---
# The page of what a manager has done, in the place of the original's.

const
  showCareerAt* = 0x4DF34'u32
  openManagers = 0xA44962'u32.listed ## how many of these pages are open

proc countPage(memory: OriginalMemory; step: int) =
  memory.write(openManagers, uint8(int(memory.read(openManagers, uint8)) + step))

proc showManagers*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over the page.
  computer.standInFor(showCareerAt, proc (computer: Computer; registers: Registers) =
    let manager = ManagerId(registers.readShort(eax))
    computer.memory.countPage(1)
    display.showManagerCareer(computer.memory.readGame, manager, computer.readCareer(manager),
                              writesWrongPlaces = wrongPlaceEndings in keptBugs)
    computer.memory.countPage(-1))

# --- Hosted world ---
# All of the game that the original has in progress, to compare it with one of ChampyToo's.

proc readWorld*(computer: Computer): World =
  ## The game as it is now.
  let memory = computer.memory
  var histories: Histories
  for file, contents in histories.mpairs:
    contents = computer.disk.readWritten(file.nameIn(memory.readSlot))
  memory.readWorld(histories)

proc readCurrentMatch*(computer: Computer): CurrentMatch =
  ## The match that is played now.
  var contest: Contest
  contest.match = computer.memory.readMatch
  computer.memory.readSkills(contest)
  CurrentMatch(match: contest.match, skills: contest.skills, skilledPlaces: contest.skilledPlaces)
