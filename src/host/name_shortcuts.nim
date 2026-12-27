## The original's table of names, without its slow loops.
##
## Creating a game adds tens of thousands of names to one sorted table. For each, the original moves
## every later record along one by one, and to find the place it copies both names in capitals for
## every comparison, measuring the text again for every letter. The one difference in memory is the
## scratch space for those copies.

import std/options
import capitals, computer, guest_memory, layout, processor

type NameRecord {.packed.} = object
  text: Address
  kind: uint8
  link: int16 ## the club or person it belongs to
  number: uint32
  count: uint16

const
  records = 0x8F06D8'u32.listed ## the table, sorted by text
  positions = 0x8C18D8'u32.listed ## and for each name's number, its position there
  nameCount = 0xA06068'u32.listed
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

func recordAt(memory: GuestMemory; position: int): NameRecord =
  memory.view(records, position + 1, NameRecord)[position]

proc makeRoom(computer: Computer) =
  ## Move every record from the new one's place on along by one, and note their new positions.
  let last = int(computer.processor[edx])
  let first = int(computer.processor[ecx])
  let table = computer.memory.view(records, last + 1, NameRecord)
  let numbered = computer.memory.view(positions, last + 1, uint32)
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

func compare(memory: GuestMemory; search: Search; position: int): int =
  memory.compareInCapitals(search.text, memory.recordAt(position).text, search.whole)

func findPlace(memory: GuestMemory; search: Search): int =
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

func fits(memory: GuestMemory; search: Search; position: int): bool =
  ## Is the record of the wanted kind, and does it belong to the same club or person?
  let record = memory.recordAt(position)
  record.kind == search.kind and
    (search.kind notin linkedKinds or search.link < 0 or record.link == search.link)

func findAmongEquals(memory: GuestMemory; search: Search; place: int): Option[int] =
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
                      last: int(computer.memory.read(nameCount, uint32)) - 1)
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
