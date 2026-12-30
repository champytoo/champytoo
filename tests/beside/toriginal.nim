## The original in the emulator: does it run, and does what helps it along do the same as its own
## routines?

import std/[monotimes, options, random, sequtils, strutils, times]
import helpers/[pairs, player, states, suites]
import host/[addresses, computer, devices, live_game, original, processor, snapshot]
import original_saves/original_memory
import sim/games except Player

# --- Does it run? ---
# The original has to start, open New Game and draw the right pictures.
#
# The checksums are of pictures that were looked at once. With the clock that moves only when
# looked at, a run is the same every time, random backgrounds included.

suite "the original":
  test "starts and opens New Game":
    let player = newPlayer(originalOnly)
    player.start
    check player.controlNumbers == [0, 4, 5, 6, 7, 99]
    check player.pictureChecksum == 3935125724'u32

    player.press(0)
    check player.controlNumbers == [0, 1, 2, 3, 4, 5, 6, 7, 8, 99]
    check player.pictureChecksum == 3587642019'u32

    player.press(0) # choose England
    check player.pictureChecksum == 854815778'u32

    player.press(doneControl)
    check player.controlNumbers == [1, 2, 3, 4, 5, 6, 7, 99]
    check player.pictureChecksum == 4293660035'u32
    player.close

  test "goes on from a snapshot as it would have without":
    let player = newPlayer(originalOnly)
    player.start
    player.press(0)
    let path = newFolder() & "/leagues"
    player.computer.saveSnapshot(player.original.program, path)
    let other = newPlayer(originalOnly)
    other.computer.restoreSnapshot(path)
    for someone in [player, other]:
      someone.press(0)
      someone.press(doneControl)
    check other.controlNumbers == [1, 2, 3, 4, 5, 6, 7, 99]
    check other.pictureChecksum == player.pictureChecksum

# --- Files ---
# What the original writes with its own C library has to end up in the file.

const
  openFile = 0xBDAE8'u32 ## the library's `fopen`, `fclose` and `fwrite`
  closeFile = 0xBE7DE'u32
  writeFile = 0xBF258'u32
  nameAt = 0x30000'u32
  modeAt = 0x30100'u32
  recordAt = 0x40000'u32
  openCount = 40 ## more than the library has room for at a time
  recordCount = 3
  recordSizes = [1, 511, 512, 4096, 5000, 43500]

proc call(player: Player; routine: Address; registers: seq[(Register, int)]): int =
  ## Call one of the library's routines.
  let answer = new int
  player.perform(proc () = answer[] = player.computer.call(routine, registers))
  answer[]

proc open(player: Player; name, mode: string): int =
  ## Open a file the way the original does.
  player.computer.memory.writeBytes(nameAt, name & "\0")
  player.computer.memory.writeBytes(modeAt, mode & "\0")
  result = player.call(openFile, @{eax: int(nameAt), edx: int(modeAt)})
  doAssert result != 0, "cannot open " & name

proc close(player: Player; stream: int) = discard player.call(closeFile, @{eax: stream})

proc write(player: Player; stream: int; data: string) =
  player.computer.memory.writeBytes(recordAt, data)
  discard player.call(writeFile, @{eax: int(recordAt), edx: data.len, ebx: 1, ecx: stream})

suite "the original's files":
  let somebody = newPlayer()
  somebody.start
  let disk = somebody.computer.disk

  test "can be opened again and again":
    for _ in 1 .. openCount: somebody.close(somebody.open("players.db1", "rb"))

  test "hold records of any size":
    for size in recordSizes:
      let name = "test" & $size & ".s16"
      let record = "Goal! ".repeat(size div 6 + 1)[0 ..< size]
      disk.replaceWritten(name, "?".repeat(size * (recordCount + 1))) # an older, longer file
      let stream = somebody.open(name, "wb")
      for _ in 1 .. recordCount: somebody.write(stream, record)
      somebody.close(stream)
      checkpoint(name)
      let isWhole = disk.readWritten(name) == record.repeat(recordCount)
      check isWhole

  test "are not made for the null device and the console":
    for name in ["nul", "CON"]:
      let stream = somebody.open(name, "wb")
      somebody.write(stream, "Goal!")
      somebody.close(stream)
      check disk.findPath(name).isNone

# --- The game in its memory ---
# Read the game in progress from the original's memory, and write it back.

suite "the game in progress":
  test "has the players and clubs that it should":
    let player = restore(mainMenu)
    let start = getMonoTime()
    let game = readGame(player.computer.memory)
    echo "    read in ", (getMonoTime() - start).inMilliseconds, " ms"
    check game.today == some(Date(year: 1997, month: 7, day: 16))
    var arsenal: ClubId
    for id, club in game.clubs:
      if club.englishShortName == "Arsenal": arsenal = id
    check game.managers[game.clubs[arsenal].manager.get].secondName == "Porter"
    var names: seq[string]
    for member in game.clubs[arsenal].squad:
      if member.isSome: names.add game.players[member.get].secondName
    check "Bergkamp" in names

  test "is the same in every byte after it was written back":
    let memory = restore(mainMenu).computer.memory
    let before = memory.readBytes(0x1000000, 0xB00000)
    let game = readGame(memory)
    for id, player in game.players: memory.writePlayer(id, player)
    for id, club in game.clubs: memory.writeClub(id, club)
    check memory.readBytes(0x1000000, 0xB00000) == before

  test "remembers what was changed":
    let memory = restore(mainMenu).computer.memory
    var changed = memory.readPlayer(PlayerId(100))
    changed.club = none(ClubId)
    changed.positions[anchor] = 2
    changed.sides[Side.center] = 1
    changed.contractEnds = some(Date(year: 2001, month: 6, day: 30))
    changed.attributes[technique] = 20
    memory.writePlayer(PlayerId(100), changed)
    check memory.readPlayer(PlayerId(100)) == changed

# --- Shortcuts ---
# The shortcuts have to leave what the original's own loops leave: two computers do the same, one
# with the shortcuts, one without, and then all of their memory is compared.

const
  withoutShortcuts = OriginalOptions(takesShortcuts: false)
  slowOriginal = OriginalOptions(takesShortcuts: false, showsOwnPages: false)
  freeMemory = 0x30000'u32 ## where a test may put things for the original to work on

type Name = object
  text: string
  kind: uint32
  link: int

proc makeNames(count: int): seq[Name] =
  ## Names of a few letters, so that many are equal, or equal but for capitals; some end in `*`.
  const letters = "abcXYZ' -\xE9\xC9\xFE\xDF"
  var random = initRand(1)
  result = @[]
  for _ in 1 .. count:
    var name = Name(kind: uint32(random.rand(5)))
    name.link = random.rand(-1 .. (if name.kind in [3'u32, 4]: 3 else: 9))
    for _ in 1 .. random.rand(1 .. 4): name.text.add random.sample(letters)
    if random.rand(19) == 0: name.text.add '*'
    result.add name

proc callWith(computer: Computer; routine: Address; name: Name): int32 =
  computer.memory.writeBytes(freeMemory, name.text & "\0")
  computer.call(routine, {eax: int(freeMemory), edx: int(name.kind), ebx: int(name.link)})

proc useNames(player: Player; names: seq[Name]): seq[int32] =
  ## Add every name, look up each and some others, and return what the routines answered.
  const addName = 0x1B704'u32
  const findName = numberOfNameAt
  const ownerCount = 0xA3AF6A'u32
  let answers = new seq[int32]
  player.perform(proc () =
    let computer = player.computer
    computer.memory.write(ownerCount.listed, 10'u16) # records that a name may belong to
    for name in names: answers[].add computer.callWith(addName, name)
    for name in names:
      for text in [name.text, name.text[0 .. 0], name.text.toUpperAscii, name.text & "q"]:
        answers[].add computer.callWith(findName, Name(text: text, kind: name.kind,
                                                       link: name.link)))
  answers[]

proc copyLetters(player: Player): seq[string] =
  ## What the routine that writes in capitals makes of every letter, alone and in a word.
  const copyInCapitals = 0x1C0A8'u32
  let copies = new seq[string]
  player.perform(proc () =
    for letter in '\1' .. '\xFF':
      for text in [$letter, "a" & letter & "z"]:
        let address = cast[uint32](player.computer.callWith(copyInCapitals, Name(text: text)))
        copies[].add player.computer.memory.readText(address))
  copies[]

proc sortPlayers(player: Player): seq[string] =
  ## Sort players with random abilities by ability, then back; returns both orders.
  const sorts = [0x39EA6'u32 .. 0x39F03'u32, 0x3A325'u32 .. 0x3A384'u32]
  const count = 700
  const size = 10
  let orders = new seq[string]
  player.perform(proc () =
    let computer = player.computer
    var random = initRand(2)
    for i in 0'u32 ..< count:
      let record = freeMemory + i * size
      for at in 0'u32 ..< size: computer.memory.write(record + at, random.rand(uint8))
      computer.memory.write(record + 6, uint16(i * 37 mod count)) # its place in the file
    let before = computer.processor.readRegisters
    let stack = before[7] - 0x1800
    computer.memory.write(stack + 0x16E8, uint16(count))
    computer.processor[esp] = stack
    computer.processor[ebp] = freeMemory
    for sort in sorts:
      computer.processor.run(sort.a.listed, sort.b.listed)
      orders[].add computer.memory.readBytes(freeMemory, count * size)
    computer.processor.writeRegisters(before))
  orders[]

proc loadHistory(player: Player; people: int): string =
  ## Read the first people of the file of past seasons into a new game; returns the file that this
  ## changes, which is blank before.
  const loadHistory = 0x3C10C'u32
  let folder = player.computer.disk
  let original = readFile(folder.findPath("plhist98.bin").get)
  let count = char(people and 0xFF) & char(people shr 8)
  folder.replaceWritten("plhist98.bin", count & original[2 .. ^1])
  let size = folder.readWritten("plhist1.s16").len
  folder.replaceWritten("plhist1.s16", '\0'.repeat(size))
  player.perform(proc () = player.computer.call(loadHistory, {eax: 1}))
  folder.readWritten("plhist1.s16")

proc countNames(player: Player; country, kind: uint32): uint32 =
  ## Let the original list the names of a kind for a country; returns how many.
  const listNames = listNamesAt
  const countAt = 0x3F000
  player.perform(proc () = player.computer.call(
      listNames, {eax: 3, edx: int(country), ebx: int(kind), ecx: int(freeMemory)},
      countAt))
  player.computer.memory.read(Address(countAt), uint32)

proc wanderAbout(player: Player): seq[uint32] =
  ## Open pages of the original's own and move players about; returns what each picture was.
  result = @[]
  for number in [2, 0, 3, 1]:
    if player.has(number): player.press(number)
    result.add player.pictureChecksum
    let draggable = player.controlNumbers.filterIt(player.isDraggable(it))
    if draggable.len > 0:
      player.holdAt(draggable[0], (300, 200), (320, 240))
      result.add player.pictureChecksum
    player.click(5, 5)
    if player.has(doneControl): player.press(doneControl)
    result.add player.pictureChecksum

suite "shortcuts":
  test "through the table of names":
    let names = makeNames(1500)
    let quick = newPlayer()
    let slow = newPlayer(withoutShortcuts)
    for player in [quick, slow]: player.start
    check quick.useNames(names) == slow.useNames(names)
    check firstDifference(quick, slow, capitalsScratch) == ""
    check quick.copyLetters == slow.copyLetters

  test "through the sorting of players":
    let quick = newPlayer()
    let slow = newPlayer(withoutShortcuts)
    for player in [quick, slow]: player.start
    check quick.sortPlayers == slow.sortPlayers
    check firstDifference(quick, slow) == ""

  test "through the players of past seasons":
    let quick = restore(created)
    let slow = restore(created, withoutShortcuts)
    let history = quick.loadHistory(250)
    check history == slow.loadHistory(250)
    check history.count({'\1' .. '\xFF'}) > 1000 # it is not blank any more
    check firstDifference(quick, slow, capitalsScratch) == ""

  test "through what is drawn":
    for state in [mainMenu, matchDay]:
      let quick = restore(state, originalOnly)
      let slow = restore(state, slowOriginal)
      check quick.wanderAbout == slow.wanderAbout
      check firstDifference(quick, slow, capitalsScratch) == ""

  test "through the names for a new player":
    let quick = restore(created)
    let slow = restore(created, withoutShortcuts)
    # Four with names of their own, the last of them few; two that have to take those of others.
    for country in [776'u32, 755, 1788, 9, 1470, 563]:
      for kind in [1'u32, 2]: # first names and family names
        let count = quick.countNames(country, kind)
        check count > 0
        check count == slow.countNames(country, kind)
        check firstDifference(quick, slow) == ""
