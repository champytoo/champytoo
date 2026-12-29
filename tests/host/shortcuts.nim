## Faster ways through the original's slowest loops, with exactly the same results.

import std/[options, tables]
import addresses, computer, live_game, processor
import original_saves/original_memory
from ui/pictures import pictureWidth

# --- Capitals ---
# The original's way of writing a text in capitals, which it compares names by.

func toCapital*(letter: char): char =
  ## The capital of a to z and of the accented letters E0 to FD; any other character as it is.
  if letter in {'a' .. 'z', '\xE0' .. '\xFD'}: char(ord(letter) - 0x20) else: letter

func toCapitals*(text: string): string =
  result = ""
  for letter in text: result.add letter.toCapital

func compareInCapitals*(memory: OriginalMemory; wanted: string; address: Address;
                        whole = true): int =
  ## Whether `wanted`, in capitals, comes before the text at `address` (negative), after it
  ## (positive), or is the same. Without `whole` it is enough that the text begins with it.
  var next = address
  for letter in wanted:
    let other = char(memory.read(next, uint8)).toCapital
    if letter != other: return cmp(letter, other)
    inc next
  if whole and memory.read(next, uint8) != 0: -1 else: 0

# --- Sort shortcuts ---
# The original's sorting of all players, done here.
#
# To choose whom to load, the original sorts some 19,000 players by ability and later back into the
# order of the file. In each pass it compares one record with every later one and swaps the two
# whenever they are the wrong way round. The order this gives to equals decides who is in the game,
# so the shortcut makes the same comparisons and swaps.

type
  PlayerRecord {.packed.} = object
    unknown0: array[5, uint8]
    ability: uint8
    fileOrder: int16
    unknown8: array[2, uint8]

const
  countAt = 0x16E8'u32 ## from `esp`
  abilityPass = 0x39EAA'u32
  abilityPassEnd = 0x39EE3'u32
  fileOrderPass = 0x3A329'u32
  fileOrderPassEnd = 0x3A364'u32

template sortPass(computer: Computer; passEnd: Address; isWrong: untyped) =
  ## Do one pass, for the record at `esi`: swap it with each later one for which `isWrong` holds.
  template cpu: untyped = computer.processor
  let count = computer.memory.read(cpu[esp] + countAt, int16).int
  let playersAt = computer.memory.view(cpu[ebp], count, PlayerRecord)
  let first = int(cpu[esi])
  for later in first + 1 ..< count:
    template one: untyped {.inject.} = playersAt[first]
    template other: untyped {.inject.} = playersAt[later]
    if isWrong: swap(one, other)
  cpu[ecx] = uint32(count)
  cpu[edx] = uint32(count)
  cpu[edi] = uint32(count - 1)
  cpu[eip] = passEnd.listed

proc sortByAbility(computer: Computer) =
  computer.sortPass(abilityPassEnd, one.ability < other.ability)

proc sortByFileOrder(computer: Computer) =
  computer.sortPass(fileOrderPassEnd, one.fileOrder > other.fileOrder)

proc takeSortShortcuts*(computer: Computer) =
  computer.onReaching(abilityPass, sortByAbility)
  computer.onReaching(fileOrderPass, sortByFileOrder)

# --- Name shortcuts ---
# The original's table of names, without its slow loops.
#
# Creating a game adds tens of thousands of names to one sorted table. For each, the original moves
# every later record along one by one, and to find the place it copies both names in capitals for
# every comparison, measuring the text again for every letter. The one difference in memory is the
# scratch space for those copies.

const
  linkedKinds = {3'u8, 4} ## a name of these kinds belongs to one record

  # The copies in capitals go to one of these places after the other.
  copies = 0x8BF998'u32.listed
  copySize = 400'u32
  copyCount = 20'u8
  lastCopy = 0xA4497D'u32.listed

  roomLoop = 0x1BD49'u32 ## it makes room for a record
  roomLoopEnd = 0x1BD91'u32
  searchRoutine = 0x1BA88'u32
  capitalsRoutine = 0x1C0A8'u32

func recordAt(memory: OriginalMemory; position: int): NameRecord =
  memory.view(nameRecords, position + 1, NameRecord)[position]

proc makeRoom(computer: Computer) =
  ## Move every record from the new one's place on along by one, and note their new positions.
  let last = int(computer.processor[edx])
  let first = int(computer.processor[ecx])
  let table = computer.memory.view(nameRecords, last + 1, NameRecord)
  let numbered = computer.memory.view(namePositions, last + 1, uint32)
  for position in countdown(last, first):
    table[position] = table[position - 1]
    numbered[table[position].number] = uint32(position)
  computer.processor[edx] = uint32(first - 1)
  computer.processor[edi] = uint32(first)
  computer.processor[eip] = roomLoopEnd.listed

type Search = object
  ## What the original looks for in the table.
  text: string
  whole: bool ## and not only a name that begins so
  kind: uint8
  link: int16 ## the club or person it belongs to
  last: int ## the last record

func compare(memory: OriginalMemory; search: Search; position: int): int =
  memory.compareInCapitals(search.text, memory.recordAt(position).text, search.whole)

func findPlace(memory: OriginalMemory; search: Search): int =
  ## The position the original's search ends at.
  if memory.compare(search, 0) == 0: return 0
  if memory.compare(search, search.last) == 0: return search.last
  var first = 0
  var last = search.last
  var previous = -1
  result = last div 2
  while result != previous:
    let order = memory.compare(search, result)
    if order >= 0: first = result
    if order <= 0: last = result
    previous = result
    result = first + (last - first) div 2

func fits(memory: OriginalMemory; search: Search; position: int): bool =
  ## Is the record of the wanted kind, and does it belong to the same club or person?
  let record = memory.recordAt(position)
  record.kind == search.kind and
    (search.kind notin linkedKinds or search.link < 0 or record.link == search.link)

func findAmongEquals(memory: OriginalMemory; search: Search; place: int): Option[int] =
  ## The first record with the same text as the one at `place` that also fits.
  var position = place
  while position > 0 and memory.compare(search, position - 1) == 0: dec position
  while position <= search.last and memory.compare(search, position) == 0:
    if memory.fits(search, position): return some(position)
    inc position
  none(int)

proc findName(computer: Computer) =
  ## Do all of the search: `al` is 0 when found, -1 or 1 when the name would go before or after the
  ## place, which goes where the caller asked for it.
  template cpu: untyped = computer.processor
  let search = Search(text: computer.memory.readText(cpu[eax]).toCapitals, whole: cpu[cl] != 0,
                      kind: uint8(cpu[dl]), link: cast[int16](uint16(cpu[bx])),
                      last: int(computer.memory.read(nameCountAt, uint32)) - 1)
  let place = computer.memory.findPlace(search)
  let order = computer.memory.compare(search, place)
  let found = if order == 0: computer.memory.findAmongEquals(search, place) else: none(int)
  let answerAt = computer.memory.read(cpu[esp] + 4, Address)
  computer.memory.write(answerAt, uint32(found.get(place)))
  cpu[eax] = if found.isSome: 0 elif order < 0: 0xFF else: 1
  computer.returnFromRoutine(stackArguments = 1)

proc copyInCapitals(computer: Computer) =
  ## Do all of the copying, with the copy's address in `eax`.
  let copy = (computer.memory.read(lastCopy, uint8) + 1) mod copyCount
  let address = copies + copy.uint32 * copySize
  let text = computer.memory.readText(computer.processor[eax])
  computer.memory.writeBytes(address, text.toCapitals & "\0")
  computer.memory.write(lastCopy, copy)
  computer.processor[eax] = address
  computer.returnFromRoutine

proc takeNameShortcuts*(computer: Computer) =
  computer.onReaching(roomLoop, makeRoom)
  computer.onReaching(searchRoutine, findName)
  computer.onReaching(capitalsRoutine, copyInCapitals)

# --- Name choice shortcuts ---
# Listing the names that a new player of some country could get.
#
# The original goes through the whole table of names up to five times, from a random place: twice
# for the names of the country itself, then for those of countries ever less like it. The shortcut
# makes it jump to the next name that fits. The original still takes that one, and draws whether it
# may come again.

const
  lookAtName = 0x66B7A'u32 ## in its loop: look at one name
  namesDone = 0x66E0F'u32 ## in its loop: is there another name to look at?
  nameOrder = 0x8C18D8'u32.listed ## which record is at each place of the table
  names = 0x8F06D8'u32.listed
  nameSize = 13'u32
  kindAt = 4'u32
  ownerAt = 5'u32 ## the country a name belongs to, as a number of a club
  clubSize = 0x5BA'u32
  regionAt = 0x1C'u32
  groupAt = 0x1E'u32

  # The original's variables, from `esp`; its marks for the names it has taken are at `esp` itself.
  lookedAt = 0xAFD4'u32
  countryAt = 0xAFE0'u32
  passAt = 0xAFE4'u32
  wantedKindAt = 0xAFEC'u32

type Choice = object
  ## What the current pass takes.
  kind, pass: uint8
  country, countries: int ## that of the player, and how many there are

func fits(memory: OriginalMemory; choice: Choice; owner: int): bool =
  ## Does this pass want the names of `owner`?
  func isAlike(offset: uint32): bool =
    memory.read(clubsAt + uint32(owner) * clubSize + offset, int16) ==
      memory.read(clubsAt + uint32(choice.country) * clubSize + offset, int16)
  if choice.pass < 3: owner == choice.country
  elif owner == choice.country: false
  elif choice.pass == 3: isAlike(groupAt)
  elif isAlike(groupAt): false
  else: isAlike(regionAt) == (choice.pass == 4)

func stopsAt(memory: OriginalMemory; choice: Choice; stack: Address; place, count: int): bool =
  ## Does the original have to look at the name at `place`? It does if the name fits, or if it is
  ## wrong in a way that the original has to report.
  let number = memory.read(nameOrder + 4 * uint32(place), int32)
  if number notin 0 ..< count: return true
  let name = names + uint32(number) * nameSize
  let owner = memory.read(name + ownerAt, int16)
  let isTaken = memory.read(stack + uint32(place), uint8) != 0
  memory.read(name + kindAt, uint8) == choice.kind and not isTaken and owner != -1 and
    (owner notin 0 ..< choice.countries or memory.fits(choice, owner))

proc skipOthers(computer: Computer) =
  ## Make the current name the next one that fits, or end the pass.
  let stack = computer.processor[esp]
  let choice = Choice(kind: 2 + computer.memory.read(stack + wantedKindAt, uint8),
                      pass: computer.memory.read(stack + passAt, uint8),
                      country: computer.memory.read(stack + countryAt, int16),
                      countries: computer.memory.read(clubCountAt, int16))
  let count = int(computer.memory.read(nameCountAt, uint32))
  var looked = int(computer.memory.read(stack + lookedAt, uint32))
  var place = int(computer.processor[esi])
  while looked < count and not computer.memory.stopsAt(choice, stack, place mod count, count):
    inc looked
    inc place
  computer.processor[esi] = uint32(place)
  if looked < count: computer.memory.write(stack + lookedAt, uint32(looked))
  else:
    computer.processor[edx] = uint32(looked)
    computer.processor[eip] = namesDone.listed

proc takeNameChoiceShortcuts*(computer: Computer) =
  computer.onReaching(lookAtName, skipOthers)

# --- History shortcuts ---
# Finding the players that the file of past seasons names, by name.
#
# For each of the file's 19,596 people the original goes through all players of the game, up to
# twice, and compares names last. The shortcut lets it look only at those with the same name; it
# still decides itself which of them is meant.

const
  loadHistory = 0x3C10C'u32 ## the routine that reads the file
  nextPlayer = 0x3C4F6'u32 ## in its search: is there another player to look at?
  currentPlayerAt = 0x14C'u32 ## from `esp`; the wanted name is at `esp` itself
  playerSize = 360'u32

type PlayersByName = Table[string, seq[int16]] ## their numbers, in order

func readPlayerName(memory: OriginalMemory; number: int16): string =
  ## A player's whole name in capitals, put together as the original does: `SHEARER,ALAN`.
  let player = playersAt + uint32(number) * playerSize
  let firstName = memory.readText(memory.read(player, Address)).toCapitals
  let familyName = memory.readText(memory.read(player + 4, Address)).toCapitals
  familyName & (if firstName.len > 0: "," else: "") & firstName

func indexPlayers(memory: OriginalMemory): PlayersByName =
  result = initTable[string, seq[int16]]()
  for number in 0'i16 ..< memory.read(playerCountAt, int16):
    result.mgetOrPut(memory.readPlayerName(number), @[]).add number

proc skipOthers(computer: Computer; playersByName: PlayersByName) =
  ## Make the current player the next one with the wanted name, or go past the last player.
  let stack = computer.processor[esp]
  let current = computer.memory.read(stack + currentPlayerAt, int16)
  let wanted = computer.memory.readText(stack).toCapitals
  var next = computer.memory.read(playerCountAt, int16)
  for number in playersByName.getOrDefault(wanted):
    if number >= current:
      next = number
      break
  computer.memory.write(stack + currentPlayerAt, next)

proc takeHistoryShortcuts*(computer: Computer) =
  var playersByName: PlayersByName # shared by the two steps
  computer.onReaching(loadHistory, proc (computer: Computer) = playersByName.clear)
  computer.onReaching(nextPlayer, proc (computer: Computer) =
    if playersByName.len == 0: playersByName = computer.memory.indexPlayers
    computer.skipOthers(playersByName))

# --- Drawing shortcuts ---
# The original's loops through a part of the picture, which go from pixel to pixel.
#
# A step does all rows but the last at once. The original does that one itself, and leaves all
# registers and its stack as it always does.

const
  hiddenPageAt = 0xA47680'u32.listed ## where the address of the hidden page is
  drawingColor = 0xADFE5C'u32.listed
  textPlaceAt = 0xADFE62'u32.listed ## of the next letter: x, then y
  letterBits = 8 ## in a row of a letter, or in a part of it if it is wider

  # Where these loops begin with a row.
  keepRow = 0x1B14C'u32 ## it remembers a part of the picture
  putBackRow = 0x1B1C9'u32
  invertRow = 0x18D2F'u32 ## it shows where something is chosen
  widePartRow = 0x1A760'u32 ## of a letter
  lastPartRow = 0x1A7E7'u32
  copyToCard = 0x191BA'u32 ## one instruction for a whole row

proc copyRows(computer: Computer; isKeeping: bool) =
  ## Copy rows from the picture, which is at `edi`, to where they are remembered, at `ebx`, or back.
  template cpu: untyped = computer.processor
  let memory = computer.memory
  let done = memory.read(cpu[esp], uint16).int
  let rows = memory.read(cpu[esp] + 4, uint16).int - done - 1
  if rows <= 0: return
  let width = int(cpu[esi] and 0xFFFF)
  let (shownAt, keptAt) = (cpu[edi], cpu[ebx])
  for row in 0 ..< rows:
    let shown = memory.place(shownAt + uint32(row * pictureWidth), width)
    let kept = memory.place(keptAt + uint32(row * width), width)
    if isKeeping: copyMem(kept, shown, width) else: copyMem(shown, kept, width)
  cpu[edi] = shownAt + uint32(rows * pictureWidth)
  cpu[ebx] = keptAt + uint32(rows * width)
  memory.write(cpu[esp], uint32(done + rows))

proc keepRows(computer: Computer) = computer.copyRows(isKeeping = true)

proc putRowsBack(computer: Computer) = computer.copyRows(isKeeping = false)

proc invertRows(computer: Computer) =
  template cpu: untyped = computer.processor
  let memory = computer.memory
  let (first, last) = (memory.read(cpu[esp] + 0xC, int16).int, cast[int16](cpu[esi] and 0xFFFF).int)
  let row = memory.read(cpu[esp] + 8, uint32)
  let rows = memory.read(cpu[esp] + 0x24, int16).int - int(row and 0xFFFF)
  if rows <= 0 or first notin 0 .. last: return
  let color = memory.read(drawingColor, uint8)
  let size = rows * pictureWidth
  let pixels = memory.view(cpu[edi], size, uint8)
  for start in countup(0, size - 1, pictureWidth):
    for x in first .. last: pixels[start + x] = pixels[start + x] xor color
  memory.write(cpu[esp] + 8, row + uint32(rows))
  cpu[edi] = cpu[edi] + uint32(size)

proc drawLetterRows(computer: Computer; width: int) =
  ## All but the last of a part of a letter, whose bits are at `edi`.
  template cpu: untyped = computer.processor
  let memory = computer.memory
  let row = cast[int16](cpu[esi] and 0xFFFF).int
  let rows = memory.read(cpu[esp] + 0x18, int16).int - row - 1
  if rows <= 0: return
  let x = memory.read(textPlaceAt, int16).int
  let y = memory.read(textPlaceAt + 2, int16).int + row
  let color = memory.read(drawingColor, uint8)
  let bits = memory.view(cpu[edi], rows, uint8)
  let start = memory.read(hiddenPageAt, Address).int + y * pictureWidth + x
  let pixels = memory.view(Address(start), rows * pictureWidth, uint8)
  for i in 0 ..< rows:
    for column in 0 ..< width:
      if (bits[i] and (0x80'u8 shr column)) != 0: pixels[i * pictureWidth + column] = color
  cpu[edi] = cpu[edi] + uint32(rows)
  cpu[esi] = cpu[esi] + uint32(rows)

proc drawWidePart(computer: Computer) = computer.drawLetterRows(letterBits)

proc drawLastPart(computer: Computer) =
  let width = computer.memory.read(computer.processor[esp] + 0x10, int16)
  computer.drawLetterRows(int(width))

proc copyRowToCard(computer: Computer) =
  ## Leave nothing for the instruction to do.
  template cpu: untyped = computer.processor
  let size = 4 * cpu[ecx]
  let memory = computer.memory
  copyMem(memory.place(cpu[edi], int(size)), memory.place(cpu[esi], int(size)), size)
  cpu[esi] = cpu[esi] + size
  cpu[edi] = cpu[edi] + size
  cpu[ecx] = 0

proc takeDrawingShortcuts*(computer: Computer) =
  computer.onReaching(keepRow, keepRows)
  computer.onReaching(putBackRow, putRowsBack)
  computer.onReaching(invertRow, invertRows)
  computer.onReaching(widePartRow, drawWidePart)
  computer.onReaching(lastPartRow, drawLastPart)
  computer.onReaching(copyToCard, copyRowToCard)

# --- Shortcuts ---
# Faster ways through the original's slowest loops, with exactly the same results.

proc takeShortcuts*(computer: Computer) =
  ## Take all of them from now on.
  computer.takeNameShortcuts
  computer.takeSortShortcuts
  computer.takeHistoryShortcuts
  computer.takeNameChoiceShortcuts
  computer.takeDrawingShortcuts
