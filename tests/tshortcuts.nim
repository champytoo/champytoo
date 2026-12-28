## The shortcuts have to leave what the original's own loops leave: two computers do the same, one
## with the shortcuts, one without, and then all of their memory is compared.

import std/[options, random, strutils]
import original_saves/[addresses, original_memory]
import host/[computer, disk, original, processor]
import comparison, player, states, suites

const
  withoutShortcuts = OriginalOptions(takesShortcuts: false)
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
  const findName = 0x1B888'u32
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
  const listNames = 0x66AB4'u32
  const countAt = 0x3F000
  player.perform(proc () = player.computer.call(
      listNames, {eax: 3, edx: int(country), ebx: int(kind), ecx: int(freeMemory)},
      countAt))
  player.computer.memory.read(Address(countAt), uint32)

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
