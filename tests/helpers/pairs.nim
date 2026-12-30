## Let the original's own page and ChampyToo's go the same way, and compare them and all of the
## memory.

import std/[options, sequtils, strutils]
import differences, known_runs, player, states
import ../host/[addresses, computer, devices, original, processor, slots]
import original_saves/original_memory
import sim/bugs
from sim/lists import PlayerId

# --- Comparison ---
# Compare all the memory of two computers that did the same thing in different ways.

type Part* = tuple[address: Address, size: int] ## of memory, by listing address

const
  # What means nothing after the shortcuts through the table of names: texts in capitals, and which
  # of them was the last.
  capitalsScratch* = @[(0x8BF998'u32, 20 * 400), (0xA4497D'u32, 1)]

  stackEnd = 0xF6F1C'u32.listed ## the lowest address the stack may reach
  # The original's C library shares out memory from several regions, each with a list of free
  # blocks. A free block needs its first bytes for that list. Where the library looks first for the
  # next block, it notes for all regions and in each: that changes also when it takes one for a
  # moment and gives it back, such as for opening a file.
  firstLooksAt = (0xF6EE0'u32.listed, 8)
  looksAt = (0xC'u32, 12)
  firstRegion = 0xF6EDC'u32.listed
  nextAt = 8'u32
  freeBlocksAt = 0x20'u32
  blockHeadSize = 12'u32

proc clear(memory: OriginalMemory; address: Address; size: int) =
  if size > 0: zeroMem(memory.place(address, size), size)

proc clearFreeBlocks(memory: OriginalMemory) =
  ## Forget what was in memory that the program has given back.
  memory.clear(firstLooksAt[0], firstLooksAt[1])
  var region = memory.read(firstRegion, Address)
  while region != 0:
    let head = region + freeBlocksAt
    var free = memory.read(head + nextAt, Address)
    while free != head:
      memory.clear(free + blockHeadSize, int(memory.read(free, uint32) - blockHeadSize))
      free = memory.read(free + nextAt, Address)
    memory.clear(region + looksAt[0], looksAt[1])
    region = memory.read(region + nextAt, Address)

proc clearMeaningless(player: Player; scratch: seq[Part]; wholeStack: bool) =
  ## Forget also what routines have left below the stack pointer, or all that is on the stack.
  let memory = player.computer.memory
  for (address, size) in scratch: memory.clear(address.listed, size)
  memory.clearFreeBlocks
  let bottom = memory.read(stackEnd, Address)
  let top = if wholeStack: player.original.program.stack else: player.computer.processor[esp]
  memory.clear(bottom, int(top - bottom))

proc firstDifference*(one, other: Player; scratch: seq[Part] = @[]; wholeStack = false): string =
  ## The first listing address at which the memory differs, other than in `scratch`; "" if there is
  ## none.
  for player in [one, other]: player.clearMeaningless(scratch, wholeStack)
  let size = int(one.computer.memory.heapTop)
  let first = one.computer.memory.view(0, size, uint8)
  let second = other.computer.memory.view(0, size, uint8)
  if not equalMem(first, second, size):
    for address in 0 ..< size:
      if first[address] != second[address]: return Address(address).toListed.toHex
  ""

# --- Pairs ---
# Let the original's own page and ChampyToo's go the same way, and compare them.
#
# A pair is two players in the same state: the first sees the original's pages. After each step the
# pages, the targets and the state of the random numbers have to be equal, in the end all memory.
# In a `comparedTest` ChampyToo can be alone: then it takes both places.

type
  Pair* = object
    original*, ours*: Player ## the same one if ChampyToo is alone
    ignoresAnswers*: bool ## the routine returns nothing, and leaves any number where answers are
    pagesAhead*: ref int ## see `compareDraws`; without it ChampyToo may never be ahead
  Mismatch* = object of CatchableError
  Note* = object
    ## What a routine left.
    what*: string ## it was asked for
    result*: string ## some memory
  Answer* = Option[int32] ## of a routine; none while its page waits for the player

const
  pictureSize* = sizeof(Picture)
  controlCount = 150
  controlSize = 22
  widthAt = 4
  clubAt = 12 ## whose page the control opens; below 0 for none
  playerAt = 14 ## the same for a player

  # Where the original keeps a line of a table while two change places. Nothing else reads it.
  swappedLine: seq[Part] = @[(0xA3AEE2'u32, 0x42)]
  # What differs because ChampyToo does not use it: the original's notes on its last box or grid, a
  # text for the printer and whether a page adds to it, the ring of texts being put together, what
  # its C library remembers of the last file that it closed, the host's places for texts and for
  # where a day goes on, the choices of the search for players with its list of who was found, the
  # table of managers that was sorted last, the words of the last longer text, a text that is
  # written anew before each use, the contract that somebody was just offered, which is copied to
  # where it belongs, what a player says or wants of one, which is read right after it was worked
  # out, the season that the page about a club writes of, which only that page and its texts read,
  # all matches of a league's schedule, which the original writes down before it takes them one by
  # one and nobody else looks at, and the font of the last text, which is another one if that had no
  # letters; each text sets it, and the career of the manager that was read last from its file. The
  # controls come first; they were compared on each page.
  pageScratch*: seq[Part] = @[(0xA0606C'u32, 0xCE4), (0xA3AF7C'u32, 0x26), (0xA06D50'u32, 0x194),
    (0x8BCEA0'u32, 10000), (0x8BF998'u32, 0x1F40), (0xA4497B'u32, 1), (0xA4497D'u32, 1),
    (0xF6CCE'u32, 26), (textPlace.toListed, 0x100), (messagePlace.toListed, 0x600),
    (0x97F4B0'u32, 0x1E0), (0x19E7A8'u32, 0x182B8),
    (0xA44F90'u32, 200 * 40), (0x8BF5B0'u32, 1000), (0x19DE48'u32, 400 * 6),
    (0xA41EA0'u32, 0x1B), (0xA3BCB8'u32, 0x1B), (0xA447A8'u32, 0x153),
    (0x9FAD40'u32, 0xA9EC), (0x18B470'u32, 0x708), (0xF41E4'u32, 2),
    (0xA06028'u32, 0x34)] # registers that the main loop keeps for a jump back to it
  awardScratch*: seq[Part] = @[(0xA3AFA4'u32, 0x685)]
    ## Where the original's page of annual awards puts each season, which ChampyToo does not need.
  # What is left when the original saves by itself, and ChampyToo in its own way: whether a light
  # blinks, the free places of its C library, what the graphics card was told last, the part of the
  # picture in its window, and what is behind the arrow, which turns meanwhile. It also turns while
  # clubs think. The whole picture was compared on each page. And into how many parts the bar on a
  # page about saving is divided, which everybody sets before they use it.
  savingScratch: seq[Part] = @[(0xF41E0'u32, 2), (0xF6EE0'u32, 8), (0xA47684'u32, 0x4C),
    (0xA06EE8'u32, 4), (videoWindow.toListed, 0x10000), (0xADFEE5'u32, 0x81)]

  # The pointer and what is below it. Some tests need this: ChampyToo is done before the mouse
  # button is let go, when the original draws it anew.
  pointerScratch*: seq[Part] = @[(videoWindow.toListed, 0x10000), (0xADFE58'u32, 0x110)]

proc expect(isRight: bool; words: varargs[string, `$`]) =
  if not isRight: raise newException(Mismatch, words.join)

func isSame*(pair: Pair; address: Address; size: int): bool =
  ## Do the two agree on a stretch of memory?
  equalMem(pair.original.computer.memory.place(address, size),
           pair.ours.computer.memory.place(address, size), size)

func findPixel(pair: Pair): string =
  ## The first place where the pages differ.
  let one = pair.original.computer.memory.view(pagePixelsAt, sizeof(Picture), uint8)
  let other = pair.ours.computer.memory.view(pagePixelsAt, sizeof(Picture), uint8)
  for i in 0 ..< sizeof(Picture):
    if one[i] != other[i]: return $(i mod pictureWidth) & "," & $(i div pictureWidth)
  ""

func hasSameControl(pair: Pair; number: int): bool =
  ## Have both the same control with this number? One without a width cannot be clicked. In a list
  ## of winners the original has another number for no club, which means the same.
  let start = controlsAt + uint32(number * controlSize)
  func isEmpty(player: Player): bool =
    player.computer.memory.read(start + widthAt, int16) == 0
  func opensNoClub(player: Player): bool =
    player.computer.memory.read(start + clubAt, int16) < 0
  pair.isSame(start, controlSize) or pair.original.isEmpty and pair.ours.isEmpty or
    pair.original.opensNoClub and pair.ours.opensNoClub and pair.isSame(start, clubAt) and
      pair.isSame(start + clubAt + 2, controlSize - clubAt - 2)

func readPlayer*(pair: Pair; number: int): PlayerId =
  ## The player whose page the control with this number opens.
  let start = controlsAt + uint32(number * controlSize)
  PlayerId(pair.original.computer.memory.read(start + playerAt, int16))

func isAlone*(pair: Pair): bool = pair.original == pair.ours

func players*(pair: Pair): seq[Player] =
  ## Both, or ChampyToo if it is alone.
  if pair.isAlone: @[pair.ours] else: @[pair.original, pair.ours]

proc openInstead*(pair: Pair; number: int; player: PlayerId) =
  ## Let a control that opens the page of a player open that of another one.
  for each in pair.players:
    let start = controlsAt + uint32(number * controlSize)
    each.computer.memory.write(start + playerAt, int16(player))

proc comparePages*(pair: Pair; where: string) =
  ## Raise unless both show the same page with the same controls.
  expect(pair.isSame(pagePixelsAt, sizeof(Picture)), where, ": the page differs at ",
      pair.findPixel)
  for number in 0 ..< controlCount:
    expect(pair.hasSameControl(number), where, ": another control ", number)
  let memory = pair.ours.computer.memory
  memory.note(pagePixelsAt, sizeof(Picture))
  memory.note(controlsAt, controlCount * controlSize)

const
  originalOnly* = OriginalOptions(takesShortcuts: true, showsOwnPages: false)
  oursToCompare* = OriginalOptions(takesShortcuts: true, showsOwnPages: true, keptBugs: allBugs)

proc noteMemory*(player: Player) =
  ## Note all of its memory, as something that is compared.
  let memory = player.computer.memory
  memory.note(0, int(memory.heapTop))

proc restorePair*(snapshot: string; ours = oursToCompare; original = originalOnly;
                  mayBeAhead = false): Pair =
  ## Both in the state of a snapshot, or only ChampyToo if it is alone. ChampyToo `mayBeAhead` for
  ## as long as `compareDraws` says.
  result.ours = restoreFrom(snapshot, ours)
  result.original = if isAlone(): result.ours else: restoreFrom(snapshot, original)
  if mayBeAhead: result.pagesAhead = new int

proc newPair*(snapshot: string; prepare: proc (memory: OriginalMemory) = nil;
              readsHistories = false): Pair =
  ## The original and ChampyToo in the state of a snapshot, such as one of a recorded season, which
  ## `prepare` may change. ChampyToo keeps the bugs of its pages. If the original does not read and
  ## write the histories itself, which `tslots` compares, its C library leaves nothing behind.
  result = restorePair(snapshot)
  if not readsHistories and not result.isAlone: result.original.computer.keepHistories
  if prepare != nil:
    for player in result.players: prepare(player.computer.memory)
  result.ours.noteMemory

proc newPair*(state: State; prepare: proc (memory: OriginalMemory) = nil): Pair =
  newPair(state.makePath, prepare)

proc compareDraws(pair: Pair; where: string) =
  ## A world finishes a transfer before it tells of it, and the original tells of it meanwhile. So
  ## until the last page of such news the world may have drawn more random numbers.
  const mostNews = 4 ## in a row about one transfer
  if pair.isSame(randomAt, 4):
    if pair.pagesAhead != nil: pair.pagesAhead[] = 0
  elif pair.pagesAhead != nil and pair.pagesAhead[] < mostNews: inc pair.pagesAhead[]
  else: raise newException(Mismatch, where & ": other random draws")

proc compareAnswers(pair: Pair; answers: seq[Answer]; where: string): Answer =
  ## Raise unless both have answered the same, or both wait on the same page.
  let (first, last) = (answers[0], answers[^1])
  expect(first.isSome == last.isSome, where, ": only one has returned")
  note(ord(last.isSome))
  if first.isSome:
    expect(pair.ignoresAnswers or (first.get and 0xFFFF) == (last.get and 0xFFFF),
           where, ": other answers")
    if not pair.ignoresAnswers: note(last.get and 0xFFFF)
  else:
    pair.comparePages(where)
    pair.compareDraws(where)
    pair.ours.computer.memory.note(randomAt, 4)
  first

proc begin(player: Player; listing: Address; registers: seq[(Register, int)];
           stackArguments: seq[int]) =
  ## Call a routine up to where it waits or returns.
  let answer = new Answer
  player.answer = answer
  player.perform(proc () = answer[] = some(player.computer.call(listing, registers,
                                                              stackArguments)))

proc begin*(pair: Pair; listing: Address; registers: openArray[(Register, int)];
            stackArguments: seq[int]; where: string): Answer {.discardable.} =
  ## Call the routine of a page in both, up to where it waits or returns, and compare.
  var answers: seq[Answer]
  for player in pair.players:
    player.begin(listing, @registers, stackArguments)
    answers.add player.answer[]
  pair.compareAnswers(answers, where)

proc begin*(pair: Pair; listing: Address; registers: openArray[(Register, int)];
            where: string): Answer {.discardable.} =
  ## The same for a routine that gets nothing on the stack.
  pair.begin(listing, registers, @[], where)

proc act*(pair: Pair; where: string; action: proc (player: Player)): Answer {.discardable.} =
  ## Do the same in both, and compare.
  var answers: seq[Answer]
  for player in pair.players:
    action(player)
    answers.add(if player.answer != nil: player.answer[] else: none(int32))
  pair.compareAnswers(answers, where)

proc press*(pair: Pair; number: int; where: string): Answer {.discardable.} =
  ## Click a control in both, and compare.
  pair.act(where, proc (player: Player) = player.press(number))

func findDifference(one, other: string): string =
  ## The first byte that differs, or "".
  for i in 0 ..< max(one.len, other.len):
    if i >= one.len or i >= other.len or one[i] != other[i]: return i.toHex(4)
  ""

proc compareNotes(expected, found: seq[Note]) =
  expect(expected.len == found.len, found.len, " results, not ", expected.len)
  for (one, other) in zip(expected, found):
    let difference = findDifference(one.result, other.result)
    expect(difference == "", one.what, ": byte ", difference, " differs")

proc doBoth*(pair: Pair; work: proc (computer: Computer): seq[Note] {.gcsafe.}) =
  ## Call routines that show nothing in both, and compare what they left each time.
  var notes: seq[ref seq[Note]]
  for player in pair.players:
    let (list, isOver, computer) = (new seq[Note], new bool, player.computer)
    notes.add list
    player.perform(proc () =
      list[] = work(computer)
      isOver[] = true)
    expect(isOver[], "a routine waits for the player")
  compareNotes(notes[0][], notes[^1][])
  for found in notes[^1][]: note(found.result)

proc inComputer*(player: Player; work: proc (computer: Computer) {.nimcall, gcsafe.}) =
  ## Do something in a computer that is of no use after it.
  player.perform(proc () = work(player.computer))
  player.close

func listPrinted(pair: Pair): seq[Part] =
  ## What the original prints for those who made it, such as the winner of a cup or a player without
  ## a first name. It goes nowhere, and ChampyToo leaves it out.
  const
    outputPart = (0xF6C66'u32, 26) # what its C library knows of the output
    bufferAt = 0xF6C6E'u32.listed # where the text is until it is written
    bufferSize = 0x1000
  let buffer = pair.original.computer.memory.read(bufferAt, Address)
  @[outputPart, (buffer.toListed, bufferSize)]

proc close*(pair: Pair) =
  for player in pair.players: player.close

proc clearPage*(memory: OriginalMemory) =
  ## Forget the page that is shown, where the two may show another one last.
  const parts = [(pagePixelsAt, sizeof(Picture)), (videoWindow, 0x10000),
                 (0xADFEE5'u32.listed, 0x80)]
    ## the picture, the part of it that the graphics card shows, and the pointer
  for (start, size) in parts: zeroMem(memory.place(start, size), size)

proc compareEverything*(pair: Pair; scratch: seq[Part] = @[]) =
  ## Compare all memory, but for what a test says means nothing. The two are of no use after it, and
  ## closed.
  for player in pair.players:
    player.computer.memory.clearUnusedDeals
    player.computer.memory.clearUnusedFlags
    player.computer.memory.clearMarks
  let meaningless = pageScratch & savingScratch & swappedLine & pair.listPrinted & scratch
  let difference = firstDifference(pair.original, pair.ours, meaningless, wholeStack = true)
  pair.ours.noteMemory
  pair.close
  expect(difference == "", "the memory differs at ", difference)
