## The files with the past of everybody, and the reports of matches. The original has one item at a
## time in memory. A new game begins with empty files, but for what the players did.

import std/options
import ../io/[layouts, official_texts, records]
import ../sim/[career_intake, careers, games, name_book]
import computer, creation_bridge, disk, guest_memory, layout, live_game, live_name_book,
    processor, slot_storage, stand_ins

type HistoryFile* = enum
  matchFacts = "mchfax", clubHistories = "clhist", playerHistories = "plhist"
  managerHistories = "mghist"

const
  sizes: array[HistoryFile, tuple[records, size: int]] = [(7000, 0x887), (2300, 0x13DD),
    (10000, 0x2D0), (400, 0xA9EC)]
  places: array[HistoryFile, Address] = [0xA42B1C'u32, 0xA433C8, 0x19DB78, 0x9FAD40]
  loadRoutines: array[HistoryFile, Address] = [0x3BDF4'u32, 0x3BF80, 0x3C65C, 0x3C804]
  saveRoutines: array[HistoryFile, Address] = [0x3BE70'u32, 0x3BFFC, 0x3C6E8, 0x3C880]
  seasonSize = 24 ## of a season in the history of a player

func nameIn*(file: HistoryFile; slot: int): string = ($file).nameIn(slot)

func itemSize*(file: HistoryFile): int = sizes[file].size
  ## How many bytes it has about each player, club, manager or match.

proc openItem(computer: Computer; file: HistoryFile; registers: Registers): DiskFile =
  ## The file at the place of an item. `eax` is the slot, `edx` the number of the item.
  result = computer.disk.open(file.nameIn(int(registers[eax] and 0xFF)), changing).get
  discard result.seek(registers.readShort(edx) * sizes[file].size, fromStart)

proc keepHistory(computer: Computer; file: HistoryFile) =
  let (place, size) = (places[file].listed, sizes[file].size)
  computer.standInFor(loadRoutines[file], proc (computer: Computer; registers: Registers): int32 =
    let stored = computer.openItem(file, registers)
    computer.memory.writeBytes(place, stored.read(size))
    stored.close)
  computer.standInFor(saveRoutines[file], proc (computer: Computer; registers: Registers): int32 =
    let stored = computer.openItem(file, registers)
    stored.write(computer.memory.readBytes(place, size))
    stored.close)

proc keepHistories*(computer: Computer) =
  ## Load and save what somebody did from now on.
  for file in HistoryFile: computer.keepHistory(file)

proc deleteHistories*(computer: Computer; slot: int) =
  for file in HistoryFile: discard computer.disk.delete(file.nameIn(slot))

func emptyContents(file: HistoryFile): string =
  newString(sizes[file].records * sizes[file].size)

proc createEmpty*(computer: Computer; file: HistoryFile; slot: int) =
  computer.disk.replaceWritten(file.nameIn(slot), file.emptyContents)

func store(contents: var string; id: PlayerId; career: Career) =
  for number, season in career:
    var bytes = newString(seasonSize)
    bytes.writeFields(season)
    let start = int(id) * sizes[playerHistories].size + number * seasonSize
    contents[start ..< start + seasonSize] = bytes

proc createCareers*(computer: Computer; slot: int; losesSingleNames, keepsWrongYears: bool) =
  ## What the players did before the game, as far as it is known.
  let memory = computer.memory
  var game = memory.readGame
  let book = memory.readBook.book
  let clubsByName = book.index(clubs)
  var reader = game.newReader(book.index(nations), clubsByName, clubsByName.findUnknownClub,
                              losesSingleNames, keepsWrongYears)
  var contents = playerHistories.emptyContents
  for entry in computer.readOfficial("plhist98.bin").readCareers:
    let found = reader.take(game, entry)
    if found.isNone: continue
    contents.store(found.get.id, found.get.career)
    memory.writePlayer(found.get.id, game.players[found.get.id])
  computer.disk.replaceWritten(playerHistories.nameIn(slot), contents)
