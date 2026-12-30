## The original's book of names, and the sentences for matches in it.

import std/[algorithm, options, sequtils, sets, strutils]
import ../io/[official_texts, records, texts]
import ../sim/[games, name_book]
import ../world/worlds
import original_memory

# --- Book of names ---
# Its records are in the order of the alphabet, and a
# second table tells for the number of each name where it is.

type StoredBook = object
  book*: NameBook
  texts: seq[Address] ## where the text of each name is, as far as it is in memory yet

func readBook*(memory: OriginalMemory): StoredBook =
  let count = int(memory.read(nameCount, uint32))
  let table = memory.view(nameRecords, count, NameRecord)
  let positions = memory.view(namePositions, count, uint32)
  result = StoredBook()
  for number in 0 ..< count:
    if positions[number] >= uint32(count): raise newException(IndexDefect, "a name has no place")
    let record = table[positions[number]]
    result.texts.add record.text
    result.book.note SharedName(text: memory.readText(record.text + 1).decode,
                                holder: record.kind.meaning(NameHolder), owner: record.link,
                                uses: int(record.count))

func textOf(live: StoredBook; number: int): Address = live.texts[number] + 1
  ## Where the text of a name begins, for the record of whoever has it.

proc storeTexts(memory: OriginalMemory; live: var StoredBook) =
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

proc writeUses(memory: OriginalMemory; names: seq[SharedName]) =
  let table = memory.view(nameRecords, names.len, NameRecord)
  let positions = memory.view(namePositions, names.len, uint32)
  for number, name in names: table[positions[number]].count = uint16(name.uses)

proc writeBook(memory: OriginalMemory; live: var StoredBook) =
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

func find*(live: StoredBook; text: string; holder: NameHolder; owner = 0): Address =
  ## Where the text of a name begins, for the record of whoever has it.
  live.textOf(live.book.numberOf(text, holder, owner).get)

# --- Sentences ---
# The original keeps those for the matches among the names. Here they are put there, and the names
# are read without them.

const
  sentencesAt = 0x1516F8'u32.listed ## the addresses of their texts
  sentenceCountAt = 0xA3AF28'u32.listed
  nobody = ClubId(0)

proc loadCommentary*(memory: OriginalMemory; commentary: string) =
  ## Put the sentences of a file into the book.
  let sentences = commentary.readCommentary
  var live = memory.readBook
  for sentence in sentences: discard live.book.share(sentence, places, 0)
  memory.writeBook(live)
  for number, sentence in sentences:
    memory.write(sentencesAt + Address(4 * number), live.find(sentence, places))
  memory.write(sentenceCountAt, int16(sentences.len))

func listSentences(memory: OriginalMemory): HashSet[Address] =
  result = initHashSet[Address]()
  for number in 0 ..< int(memory.read(sentenceCountAt, int16)):
    result.incl memory.read(sentencesAt + uint32(4 * number), Address)

func renumber(names: var HolderNames; numbers: seq[int]) =
  names = HolderNames(first: numbers[names.first], second: numbers[names.second])

func renumber(transfer: var FeeRecord; numbers: seq[int]) =
  ## Where there was no transfer yet, the original has the first name and club. It also has that
  ## club where nobody has noted who bought the player, as in the records of a club.
  if transfer.date.isNone:
    transfer = FeeRecord()
    return
  transfer.firstName = numbers[transfer.firstName]
  transfer.secondName = numbers[transfer.secondName]
  if transfer.newClub == some(nobody): transfer.newClub = none(ClubId)

func renumber(page: var SeasonPage; numbers: seq[int]) =
  for record in page.records.seasons.mitems: record.names.renumber(numbers)
  page.records.bestAverage.names.renumber(numbers)
  page.records.goalsInMatch.names.renumber(numbers)
  page.dearestPurchase.renumber(numbers)
  page.dearestSale.renumber(numbers)

func renumberNames*(world: World; numbers: seq[int]) =
  ## Let whoever refers to a name have its new number.
  world.game.dearestTransfer.renumber(numbers)
  for club in world.game.clubs.items.mitems:
    club.dearestPurchase.renumber(numbers)
    club.dearestSale.renumber(numbers)
  for annals in world.clubAnnals.items.mitems:
    annals.season.renumber(numbers)
    annals.best.renumber(numbers)
    for kept in annals.past.mitems:
      var page = kept.value
      page.renumber(numbers)
      kept = page.inBytes

func isFormerSentence(name: SharedName): bool =
  ## Is it one of those for the matches of 96/97? They begin with a number, such as `0001A`.
  const digits = 4
  name.holder == places and name.text.len > digits and
    name.text[0 ..< digits].allCharsInSet(Digits) and name.text[digits] in UppercaseLetters

proc readNamesAlone*(memory: OriginalMemory; world: World) =
  ## Read the names into a world, and let whoever refers to one have its new number.
  let live = memory.readBook
  let sentences = memory.listSentences
  var numbers: seq[int]
  for number, name in live.book.names:
    numbers.add world.names.names.len
    if live.textOf(number) notin sentences and not name.isFormerSentence: world.names.note name
  world.renumberNames(numbers)
