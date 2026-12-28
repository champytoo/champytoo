## The sentences for the matches, which the original keeps in its book of names, and that book
## without them.

import std/[options, sets]
import ../io/official_texts
import ../world/worlds
import addresses, original_memory, stored_name_book

const
  commentaryFile* = "eng_mtch.txt" ## which the game comes with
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
    for page in annals.past.mitems: page.renumber(numbers)

proc readNamesAlone*(memory: OriginalMemory; world: World) =
  ## Read the names into a world, and let whoever refers to one have its new number.
  let live = memory.readBook
  let sentences = memory.listSentences
  var numbers: seq[int]
  for number, name in live.book.names:
    numbers.add world.names.names.len
    if live.textOf(number) notin sentences: world.names.note name
  world.renumberNames(numbers)
