## The book of names in the original's memory. Its records are in the order of the alphabet, and a
## second table tells for the number of each name where it is.

import std/[algorithm, options, sequtils]
import ../io/texts
import ../sim/[games, name_book]
import guest_memory, layout, live_game, live_names

type LiveBook* = object
  book*: NameBook
  texts: seq[Address] ## where the text of each name is, as far as it is in memory yet

func readBook*(memory: GuestMemory): LiveBook =
  let count = int(memory.read(nameCount, uint32))
  let table = memory.view(nameRecords, count, NameRecord)
  let positions = memory.view(namePositions, count, uint32)
  result = LiveBook()
  for number in 0 ..< count:
    if positions[number] >= uint32(count): raise newException(IndexDefect, "a name has no place")
    let record = table[positions[number]]
    result.texts.add record.text
    result.book.note SharedName(text: memory.readText(record.text + 1).decode,
                                holder: NameHolder(record.kind), owner: record.link,
                                uses: int(record.count))

func textOf*(live: LiveBook; number: int): Address = live.texts[number] + 1
  ## Where the text of a name begins, for the record of whoever has it.

proc storeTexts(memory: GuestMemory; live: var LiveBook) =
  ## Put the new texts into memory. In front of each is a space, as the original has it.
  var data = ""
  var starts: seq[int]
  for number in live.texts.len ..< live.book.names.len:
    starts.add data.len
    data.add " " & live.book.names[number].text.encode & "\0"
  if starts.len == 0: return
  let start = memory.allocate(uint32(data.len)).get
  memory.writeBytes(start, data)
  for offset in starts: live.texts.add start + Address(offset)

proc writeUses(memory: GuestMemory; names: seq[SharedName]) =
  let table = memory.view(nameRecords, names.len, NameRecord)
  let positions = memory.view(namePositions, names.len, uint32)
  for number, name in names: table[positions[number]].count = uint16(name.uses)

proc writeBook*(memory: GuestMemory; live: var LiveBook) =
  ## Keep all that is new in the book.
  let names = live.book.names
  if names.len == live.texts.len: # then it stays in the order that it has
    memory.writeUses(names)
    return
  if names.len > mostNames: raise newException(ValueError, "there are too many names")
  memory.storeTexts(live)
  let inCapitals = names.mapIt(it.text.toCapitals)
  let numbers = toSeq(0 .. names.high).sorted(proc (one, other: int): int =
    cmp((inCapitals[one], one), (inCapitals[other], other)))
  let table = memory.view(nameRecords, names.len, NameRecord)
  let positions = memory.view(namePositions, names.len, uint32)
  for position, number in numbers:
    let name = names[number]
    table[position] = NameRecord(text: live.texts[number], kind: uint8(ord(name.holder)),
                                 link: int16(name.owner), number: uint32(number),
                                 count: uint16(name.uses))
    positions[number] = uint32(position)
  memory.write(nameCount, uint32(names.len))

func find*(live: LiveBook; text: string; holder: NameHolder; owner = 0): Address =
  ## Where the text of a name begins, for the record of whoever has it.
  live.textOf(live.book.numberOf(text, holder, owner).get)

proc writeNames*(memory: GuestMemory; live: LiveBook; id: ClubId; team: Club) =
  ## Let the record of a team have its names.
  let (start, _) = id.placeOf
  let holder = if team.continent.isSome: nations else: clubs
  let texts = [live.find(team.shortName, holder), live.find(team.longName, holder),
               live.find(team.englishShortName, holder), live.find(team.englishLongName, holder),
               live.find(team.nationality, places), live.find(team.town, places),
               live.find(team.ground, places)]
  for i, text in texts: memory.write(start + Address(4 * i), text)

proc writeNames*[Id: PlayerId | ManagerId](memory: GuestMemory; live: LiveBook; id: Id;
                                          person: Player | Manager) =
  let (start, _) = id.placeOf
  let nation = int(person.nation.get)
  memory.write(start, live.find(person.firstName, firstNames, nation))
  memory.write(start + 4, live.find(person.secondName, familyNames, nation))
