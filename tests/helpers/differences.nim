## What is not the same in two worlds, and which differences are meant to be there.

import std/[algorithm, options, sequtils, strutils]
import original_saves/[game_reader, original_memory]
import sim/[games, lists, name_book]
import sim/competitions/group_stages
import world/[guests, player_facts, worlds]

# --- Differences ---
# What is not the same in two worlds, or in any two things of the same kind.

const tolerance = 1e-9 ## of a number with a fraction, as others may reckon with more digits

func isClose(one, other: float): bool = abs(one - other) <= tolerance * max(abs(one), abs(other))

func describe[T](one, other: T): string = ": " & $one & " is not " & $other

func findDifference*[T](one, other: T): string =
  ## Where the first thing is that differs, and how, such as `.game.players[7].wage: 500.0 is not
  ## 450.0`. Empty if there is none.
  template compare(name: string; mine, others: untyped) =
    let difference = findDifference(mine, others)
    if difference != "": return name & difference
  template compareItems(mine, others: untyped) {.used.} = # by some types only
    if mine.len != others.len: return ".len" & describe(mine.len, others.len)
    for place, item in mine: compare("[" & $place & "]", item, others[place])
  when T is NameBook: compare(".names", one.names, other.names)
  elif T is List: compareItems(one.items, other.items)
  elif T is Stored:
    if one != other: compare("", one.value, other.value)
  elif T is StoredRow:
    if one.len != other.len: return describe(one.len, other.len)
    if one != other:
      for place in 0 ..< one.len: compare("[" & $place & "]", one[place], other[place])
  elif T is Option:
    if one.isSome != other.isSome: return describe(one.isSome, other.isSome)
    if one.isSome: compare("", one.get, other.get)
  elif T is seq | array: compareItems(one, other)
  elif T is ref: compare("", one[], other[])
  elif T is object | tuple:
    for name, mine, others in fieldPairs(one, other): compare("." & name, mine, others)
  elif T is float:
    if not isClose(one, other): return describe(one, other)
  elif T is string:
    if one != other: return describe(one.escape, other.escape)
  else:
    if one != other: return describe(one, other)
  ""

# --- Expected differences ---
# What differs between a world of the original and one of ChampyToo in the same state, and is meant
# to. Before the two are compared, the first gets it from the second.

proc forgetOldContracts(hosted, own: var seq[Deal]) =
  ## The original's memory does not tell whether somebody was offered a contract yet, or whether
  ## one of an earlier deal is still there.
  for number in 0 ..< min(hosted.len, own.len):
    for place in 0 ..< min(hosted[number].bids.len, own[number].bids.len):
      template bid(deals: untyped): untyped = deals[number].bids[place]
      if own.bid.contract.isNone: hosted.bid.contract = none(Contract)
      for i in 0 ..< min(hosted.bid.exchanges.len, own.bid.exchanges.len):
        if own.bid.exchanges[i].contract.isNone: hosted.bid.exchanges[i].contract = none(Contract)

func isNamesake(world: World; name: ReportedName): bool =
  ## Is there somebody else by now with the number and the name of a player in a report, who has
  ## left? The original takes him for the same one.
  if name.player.isNone or world.isForgotten(name.player.get): return false
  let player = world.readPlayer(name.player.get)
  (player.firstName, player.secondName) == (name.firstName, name.secondName)

template isSpelledOtherwise(one, other: untyped): bool =
  ## Is it the same name but for capitals?
  (one.firstName, one.secondName) != (other.firstName, other.secondName) and
    one.firstName.toCapitals == other.firstName.toCapitals and
    one.secondName.toCapitals == other.secondName.toCapitals

func changeReports*(world: World; change: proc (number: int; report: var MatchReport) {.
    noSideEffect.}) =
  ## Change all of them, with their numbers.
  var changed: StoredRow[MatchReport]
  for number in 1 .. world.reports.len:
    var report = world.readReport(number)
    change(number, report)
    changed.add report
  world.reports = changed

proc settleReports*(world: World) =
  ## Let the reports themselves have no players who have left, as those of the original do.
  world.changeReports(proc (number: int; report: var MatchReport) = discard)
  world.reportsBefore.items = @[]

proc shareSpellings(hosted, own: World) =
  ## The original writes a name into a report, or into the notes about a manager, as whoever had it
  ## first, with or without capitals. In a report it then does not know its owner again.
  for id, notes in hosted.managerNotes.items.mpairs:
    for number in 0 ..< min(notes.len, own.managerNotes.items[id].len):
      let other {.cursor.} = own.managerNotes.items[id][number].deal
      if notes[number].deal.isSpelledOtherwise(other):
        notes[number].deal.firstName = other.firstName
        notes[number].deal.secondName = other.secondName

proc shareNames(hosted: var MatchReport; own: MatchReport; world: World) =
  ## The same for those in a report.
  for side, names in hosted.names.mpairs:
    for shirt, name in names.mpairs:
      let other {.cursor.} = own.names[side][shirt]
      if name.isSpelledOtherwise(other): name = other
      elif other.player.isNone and world.isNamesake(name):
        name.player = none(PlayerId)

func keepAsOriginal(incidents: seq[Incident]): seq[Incident] =
  ## The original has room for 40. After that it goes on with the second one again.
  const room = 40
  result = @[]
  for incident in incidents:
    if result.len == room: result.setLen(1)
    result.add incident

proc shareReports(hosted, own: World) =
  ## ChampyToo keeps all incidents of a match with a very long shootout.
  if hosted.reports == own.reports: return
  hosted.changeReports(proc (number: int; report: var MatchReport) =
    if number > own.reports.len: return
    let other = own.reports[number - 1]
    report.shareNames(other, own)
    if report.match.incidents == other.match.incidents.keepAsOriginal:
      report.match.incidents = other.match.incidents)

proc shareUnplannedRounds(hosted, own: World) =
  ## The original alone does not note where the rounds of a new competition end, nor that young
  ## countries have one when their first match is arranged. Nobody has planned those, so they have
  ## no date. Nor does it note that there is a round when two have to play for a title.
  for id in own.game.competitions.ids:
    template rounds(world: World): untyped = world.game.competitions[id].rounds
    let common = min(hosted.rounds.len, own.rounds.len)
    let others = hosted.rounds[common .. ^1] & own.rounds[common .. ^1]
    let isDecider = deciderPlans.anyIt(own.game.famous[it.cup] == id)
    if others.allIt(it.date.isNone) or isDecider and hosted.rounds.len == 0:
      hosted.rounds = hosted.rounds[0 ..< common] & own.rounds[common .. ^1]

proc shareUnusedFlags(hosted, own: World) =
  ## Nothing reads these, of guests once they are gone, and the original can leave anything there.
  for id, player in hosted.game.players.items.mpairs:
    if id < own.game.players.len: player.hasExtended = own.game.players.items[id].hasExtended
  for guest in hosted.formerGuests.mitems:
    if own.isForgotten(guest.id): continue
    let same = own.findGuest(guest.id).player
    guest.player.hasExtended = same.hasExtended
    guest.player.isUnavailable = same.isUnavailable
    guest.player.matchShirt = same.matchShirt

proc shareMorePlaces(hosted, own: World) =
  ## The original has no places for so many competitions.
  for id, annals in hosted.playerAnnals.items.mpairs:
    if id >= own.playerAnnals.len: continue
    template others: untyped = own.playerAnnals.items[id].eligibilities
    for number in mostInOriginal ..< mostCompetitions: annals.eligibilities[number] = others[number]

proc shareForgotten(hosted, own: World) =
  ## The original forgets the managers of the month when a season ends, and what clubs did and who
  ## won awards after fifteen seasons.
  const (seasonsOfClubs, seasonsOfAwards) = (14, 13)
  hosted.pastMonths = own.pastMonths
  for id, annals in hosted.clubAnnals.items.mpairs:
    if id >= own.clubAnnals.len or annals.past.len < seasonsOfClubs: continue
    template others: untyped = own.clubAnnals.items[id].past
    for number in annals.past.len ..< others.len: annals.past.add others[number]
  if hosted.trophies.seasons.len >= seasonsOfAwards:
    for number in hosted.trophies.seasons.len ..< own.trophies.seasons.len:
      hosted.trophies.seasons.add own.trophies.seasons[number]

proc shareNameOrder*(hosted, own: World) =
  ## The original names a few competitions in another order than the rest. No name comes before
  ## those of competitions, and nobody asks which of them was first.
  template shared(world: World): untyped = world.names.names
  let count = own.shared.countIt(it.holder == competitions)
  func isBefore(one, other: SharedName): int = cmp((one.text, one.owner), (other.text, other.owner))
  if hosted.shared.len < count or
      hosted.shared[0 ..< count] == own.shared[0 ..< count]: return
  if hosted.shared[0 ..< count].sorted(isBefore) == own.shared[0 ..< count].sorted(isBefore):
    hosted.shared[0 ..< count] = own.shared[0 ..< count]

proc shareExpected*(hosted, own: World) =
  ## All of that.
  settleReports(own)
  shareNameOrder(hosted, own)
  forgetOldContracts(hosted.deals, own.deals)
  shareSpellings(hosted, own)
  shareReports(hosted, own)
  shareUnplannedRounds(hosted, own)
  shareUnusedFlags(hosted, own)
  shareMorePlaces(hosted, own)
  shareForgotten(hosted, own)

# --- Leftovers ---
# What the original leaves behind the end of its lists. It means nothing: whoever makes a list
# longer writes everything that is read of the new item. So both may have something else there. The
# same goes for marks that are taken away before each use, and for the last digit of a fraction.

type Row = object
  ## Items of the same kind one behind the other.
  start: Address
  size, most: int
  count: int ## how many of them are used

const
  deals = Row(start: 0xA08168'u32, size: 0x341, most: 200)
  dealCountAt = 0xA3AF24'u32
  (bidsAt, bidCountAt) = (0x7'u32, 0x340'u32) ## in a deal
  (exchangesAt, exchangeCountAt) = (0x10'u32, 0xF'u32) ## in a bid

func place(row: Row; number: int): Address = row.start + uint32(number * row.size)

proc clearRest(memory: OriginalMemory; row: Row) =
  let rest = (row.most - row.count) * row.size
  if rest > 0: zeroMem(memory.place(row.place(row.count).listed, rest), rest)

proc clearUnusedDeals*(memory: OriginalMemory) =
  ## Forget the deals about players that are over, with their bids and exchanges.
  func countAt(place: Address): int = int(memory.read(place.listed, uint8))
  var used = deals
  used.count = int(memory.read(dealCountAt.listed, int16))
  memory.clearRest(used)
  for number in 0 ..< used.count:
    let deal = used.place(number)
    let bids = Row(start: deal + bidsAt, size: 0xA5, most: 5, count: countAt(deal + bidCountAt))
    memory.clearRest(bids)
    for i in 0 ..< bids.count:
      let bid = bids.place(i)
      memory.clearRest(Row(start: bid + exchangesAt, size: 0x27, most: 3,
                           count: countAt(bid + exchangeCountAt)))

proc clearUnusedFlags*(memory: OriginalMemory) =
  ## Make equal what means the same: in the career in memory, any number says that a tribunal set
  ## the fee. And nothing reads the last byte of a player's contract, which is copied with it.
  const
    (careerAt, seasons, seasonSize, tribunalAt) = (0x19DB78'u32, 30, 24, 13)
    (contractEndAt, playerSize, playerCountAt) = (0x1F3E3E'u32, 0x168, 0xA3AF32'u32)
  for season in 0 ..< seasons:
    let place = listed(careerAt + uint32(season * seasonSize + tribunalAt))
    if memory.read(place, uint8) != 0: memory.write(place, 1'u8)
  for player in 0 ..< int(memory.read(playerCountAt.listed, int16)):
    memory.write(listed(contractEndAt + uint32(player * playerSize)), 0'u8)

proc clearMarks*(memory: OriginalMemory) =
  ## Forget which clubs had their turn, in plans, draws or news. Everybody who marks clubs first
  ## takes all marks away.
  const markAt = 0x32'u32 ## in a club's record
  for number in 0 ..< memory.countClubs:
    memory.write(ClubId(number).placeOf.address + markAt, 0'i16)
