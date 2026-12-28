## Compare games that were created in different ways: the port puts names at other places, and
## leaves out what nobody reads.

import std/[algorithm, sequtils, strutils, tables]
import host/[computer, disk, layout, live_names]
import original_saves/[game_reader, original_memory, stored_name_book]
import sim/games except Player
import sim/name_book
import comparison, known_runs, pairs
from player import Player, computer

type
  Records = object
    ## Where the original has all of a kind.
    start: Address
    size: int
    count: Address
    names: int ## how many addresses of names each one begins with
  Unused = tuple[offset, size: int] ## in a record
  View = object
    ## What a computer has in its memory. What means the same has the same bytes.
    data: string
    names: seq[SharedName]
    order: seq[int] ## of the names in their table
    isSorted: bool ## by the alphabet

const
  (memoryStart, memoryEnd) = (0x10000'u32, 0xFF0000'u32) ## of all but the heap
  stackEnd = 0xF6F1C'u32
  clubRecords = Records(start: 0x585260, size: 0x5BA, count: 0xA3AF6A, names: 7)
  playerRecords = Records(start: 0x1F3DE0, size: 0x168, count: 0xA3AF32, names: 2)
  managerRecords = Records(start: 0x1EFDB0, size: 0x27, count: 0xA3AF30, names: 2)
  competitionRecords = Records(start: 0x172D08, size: 0x7D4, count: 0xA3AF2C, names: 4)
  sentenceRecords = Records(start: 0x1516F8, size: 4, count: 0xA3AF28, names: 1)
  (squadAt, squadSizeAt) = (0xDA, 0x120)
  (hostAt, roundsAt, roundSize, noRound) = (0x674, 0x676, 7, '\xFF')
  (nationAt, playAt, wageLimitAt) = (0x1C, 0x40, 0x5F)
  dearestAt = [0x434, 0x44D]
  dearestNames = [0xA433AB'u32, 0xA433AF] ## as numbers

  # What the original leaves at 0 until the game begins, where the port already says that there is
  # nobody: the shirts of a team and its shortlist, and the last teams of a manager.
  laterInClub: seq[Unused] = @[(0x125, 64), (0x179, 80)]
  laterInManager: seq[Unused] = @[(0x10, 4)]
  # What nobody reads: whose past was found, and where a player is on loan who is not.
  neverInPlayer: seq[Unused] = @[(0x28, 1), (0xBF, 2)]
  # The records of all histories that were read or written last.
  histories: seq[Part] = @[(0xA42B1C'u32, 0x887), (0xA433C8'u32, 0x13DD), (0x19DB78'u32, 0x2D0),
                           (0x9FAD40'u32, 0xA9EC)]
  # The page, which has its own comparison, with what the graphics card was told last, and where and
  # in which letters something was drawn last, such as how far the loading was.
  page: seq[Part] = @[(0xA47684'u32, 0x4C), (0xA47702'u32, 640 * 480), (0xADFE58'u32, 14),
                      (0xF41E0'u32, 6), (0xA06EE8'u32, 4)]
  # When the last page was opened. Where nobody plays, the port looks at the time once more.
  pageOpened: seq[Part] = @[(0xA06060'u32, 4)]
  # How the original reads a file: the fields of a database, and what its C library knows of files
  # and of the memory that it shares out.
  reading: seq[Part] = @[(0x8EFF08'u32, 2000), (0xA06064'u32, 4), (0xA3AF88'u32, 2),
                         (0xA4497F'u32, 1), (0xF6C66'u32, 6 * 26), (0xF7CF5'u32, 1),
                         (0xF6EDC'u32, 0x10)]

func placeOf(address: Address): int = int(address - memoryStart)

func clear(view: var View; start, size: int) =
  for i in start ..< start + size: view.data[i] = '\0'

func write(view: var View; place: int; number: int16 | int32) =
  copyMem(addr view.data[place], addr number, sizeof(number))

func read(view: View; place: int; T: typedesc): T =
  result = default(T)
  copyMem(addr result, addr view.data[place], sizeof(T))

iterator items(view: View; records: Records): int =
  ## Where each record is.
  for number in 0 ..< int(view.read(records.count.placeOf, int16)):
    yield records.start.placeOf + number * records.size

func forget(view: var View; records: Records; unused: seq[Unused]) =
  for place in view.items(records):
    for (offset, size) in unused: view.clear(place + offset, size)

func forgetWithoutMonth(view: var View) =
  ## The day of a date means nothing without a month.
  for place in view.items(playerRecords):
    for date in [0x4C, 0x4F]:
      if view.data[place + date + 1] == '\0': view.clear(place + date, 3)

func forgetNoTransfers(view: var View) =
  ## Of the dearest purchase and sale of a club, nobody asks for the clubs before there is a date.
  for place in view.items(clubRecords):
    for record in dearestAt:
      if view.data[place + record + 1] == '\0': view.clear(place + record + 0xB, 4)

func forgetPlayOfNobody(view: var View) =
  ## How clubs play that are no real ones, and so in no country: the original asks country -1.
  for place in view.items(clubRecords):
    if view.read(place + nationAt, int16) == -1: view.clear(place + playAt, 2)

func roundWageLimits(view: var View) =
  ## To pence, as the original's processor reckons with more digits than the port.
  for place in view.items(clubRecords):
    let limit = view.read(place + wageLimitAt, float64)
    view.write(place + wageLimitAt, int32(limit * 100))
    view.clear(place + wageLimitAt + 4, 4)

func forgetEndOfSquads(view: var View) =
  for place in view.items(clubRecords):
    let size = ord(view.data[place + squadSizeAt])
    view.clear(place + squadAt + 2 * size, 2 * (mostSquadPlayers - size))

proc numberNames(view: var View; memory: OriginalMemory; isRestored: bool) =
  ## Put the number of a name in the place of each address of its text. In a restored game that is
  ## the first name with this text.
  let count = int(memory.read(nameCount, uint32))
  let table = memory.view(nameRecords, count, NameRecord)
  var numbers: Table[Address, int]
  var firsts: Table[string, int]
  var last = ""
  view.isSorted = true
  for position in 0 ..< count:
    let number = int(table[position].number)
    let text = view.names[number].text
    numbers[table[position].text + 1] =
      if isRestored: firsts.mgetOrPut(text, number) else: number
    let name = text.toCapitals
    view.isSorted = view.isSorted and last <= name
    view.order.add number
    last = name
  for records in [clubRecords, playerRecords, managerRecords, competitionRecords, sentenceRecords]:
    for place in view.items(records):
      for i in 0 ..< records.names:
        let address = view.read(place + 4 * i, Address)
        if address != 0: view.write(place + 4 * i, int32(numbers[address]))
  for place in dearestNames:
    # Which one of equal names it is does not matter.
    let number = view.read(place.placeOf, int32)
    let text = view.names[number].text
    for i, name in view.names:
      if name.text == text: view.write(place.placeOf, int32(i))
  view.clear(nameRecords.toListed.placeOf, count * sizeof(NameRecord))
  view.clear(namePositions.toListed.placeOf, count * sizeof(uint32))

func sortCompetitionNames(view: var View) =
  ## By the alphabet. The original names a few competitions in another order than the rest, but no
  ## name comes before those of competitions, and nobody asks which of them was first.
  let names = view.names
  var count = 0
  while names[count].holder == competitions: inc count
  let sorted = toSeq(0 ..< count).sortedByIt((names[it].text, names[it].owner))
  var newNumbers: Table[int, int]
  for newNumber, number in sorted:
    view.names[newNumber] = names[number]
    newNumbers[number] = newNumber
  for place in view.items(competitionRecords):
    for i in 0 ..< competitionRecords.names:
      let number = int(view.read(place + 4 * i, int32))
      view.write(place + 4 * i, int32(newNumbers[number]))

func completeCompetitions(view: var View) =
  ## What the original leaves at 0, but for the port has a meaning: a mark for the end of the rounds
  ## of a competition that has none yet, and that it is held at no certain place. The first club,
  ## which has the number 0, is no real one.
  for place in view.items(competitionRecords):
    if view.read(place + hostAt, int16) == 0: view.write(place + hostAt, -1'i16)
    let first = place + roundsAt
    if view.data[first ..< first + roundSize] == repeat('\0', roundSize):
      view.data[first] = noRound

proc look(player: Player; hasBegun, isRestored: bool): View =
  let memory = player.computer.memory
  result = View(data: memory.readBytes(memoryStart.listed, int(memoryEnd - memoryStart)),
                names: memory.readBook.book.names)
  for (address, size) in pageScratch & capitalsScratch & histories & reading & page & pageOpened:
    if address in memoryStart ..< memoryEnd: result.clear(address.placeOf, size)
  let stack = memory.read(stackEnd.listed, Address).toListed
  if stack in memoryStart ..< memoryEnd:
    result.clear(stack.placeOf, int(player.original.program.stack.toListed - stack))
  result.numberNames(memory, isRestored)
  if not isRestored: result.sortCompetitionNames
  result.completeCompetitions
  result.forget(playerRecords, neverInPlayer)
  result.forgetWithoutMonth
  result.forgetEndOfSquads
  result.forgetNoTransfers
  result.forgetPlayOfNobody
  result.roundWageLimits
  if not hasBegun:
    result.forget(clubRecords, laterInClub)
    result.forget(managerRecords, laterInManager)

func describe(view: View; place: int): string =
  ## Which byte of the memory it is.
  for (name, records) in {"club": clubRecords, "player": playerRecords, "manager": managerRecords}:
    for start in view.items(records):
      if place - start in 0 ..< records.size:
        return name & " " & $((place - records.start.placeOf) div records.size) & " +" &
          (place - start).toHex(3)
  toHex(Address(place) + memoryStart)

func findDifference(one, other: View): string =
  ## What is not the same in both, or "".
  if one.names.len != other.names.len: return "another number of names"
  for number, name in one.names:
    if name != other.names[number]: return $name & " is " & $other.names[number]
  for place, value in one.data:
    if value != other.data[place]:
      return one.describe(place) & " is " & ord(other.data[place]).toHex(2) & ", not " &
        ord(value).toHex(2)
  ""

proc note(view: View) =
  note(view.data)
  for name in view.names: note($name)
  for number in view.order: note(number)

proc findDifference*(pair: Pair; hasBegun = true; isRestored = false): string =
  ## What is not the same for the original and the port, or "". Before the game has begun some of it
  ## means nothing yet. The port sorts new names better than the original, but those of a saved game
  ## keep their order.
  let other = pair.port.look(hasBegun, isRestored)
  let one = if pair.isAlone: other else: pair.original.look(hasBegun, isRestored)
  note(other)
  if (if isRestored: one.order == other.order else: other.isSorted): findDifference(one, other)
  else: "the names are in disorder"

proc putGame*(player, saved: Player; slot: int) =
  ## Give somebody the files of the game in the first slot of another.
  const ending = "1.s16"
  for name in saved.computer.disk.writtenFiles:
    if name.endsWith(ending):
      player.computer.disk.replaceWritten(name[0 ..< ^ending.len] & $slot & ".s16",
                                          saved.computer.disk.readWritten(name))

proc exchangeClubNames*(memory: OriginalMemory) =
  ## The original restores the first two of a club's names in the wrong order. Nobody reads them.
  for id in memory.readGame.clubs.ids:
    let place = id.placeOf.address
    let (first, second) = (memory.read(place, Address), memory.read(place + 4, Address))
    memory.write(place, second)
    memory.write(place + 4, first)
