## Players who change clubs, against the original.

import std/[os, sequtils]
import host/[computer, layout, live_deals, live_game, market_bridge, original, processor]
import io/texts
import original_saves/original_memory
import sim/[bugs, random, teams]
import sim/transfers/[market, moves]
import leftovers, pairs, player, states, suites

const
  months = ["1997-08", "1998-01", "1998-04", "1998-06"] ## as recorded by `season`
  moveCount = 60 ## in a month
  (contractAt, rejectedAt) = (0xA3BCB8'u32.listed, messagePlace)
  (dayAt, monthAt, yearAt) = (0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed)
  marketParts = [(0xF6ED8'u32, 4), (0xA3AF24'u32, 4), (0xF9850'u32, 4000 * 0x15),
                 (0x585260'u32, 1500 * 0x5BA), (0x1F3DE0'u32, 8000 * 0x168),
                 (0x19DB78'u32, 30 * 24), (0xA433A8'u32, 0x19)]
    ## the random numbers, how many deals and transfers there are, the transfers, the clubs, the
    ## players, the last career that was looked at and the dearest transfer
  withoutPagesAt = 0xA4495F'u32.listed ## whether nobody reads messages
  (notTold, nobody) = (-1, 0)
  shownLast = [(videoWindow, 0x10000), (0xADFEE5'u32.listed, 0x80)]
    ## a part of the picture and the pointer, which the original turns while the clubs think
  lastTribunalAt = 0x19DB85'u32.listed ## of the latest season of a career: did one set the fee?
  rejections = ["", "Leeds", "Leeds and Chelsea"]

type Terms = object
  ## How a player comes to a club.
  kind: TransferKind
  fee: float
  tribunal, exchanges: int

proc readMarket(memory: OriginalMemory): string =
  memory.clearUnusedFlags
  result = ""
  for (start, size) in marketParts: result.add memory.readBytes(start.listed, size)

proc prepareContract(memory: OriginalMemory; wage: float; year: int; rejected: string) =
  ## Put down what the next player signs, and whom he did not want.
  memory.write(contractAt, wage)
  for i, part in [1, 7, 97, 30, 6, year - 1900, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 0]:
    memory.write(contractAt + 8 + uint32(i), uint8(part))
  memory.writeBytes(rejectedAt, rejected.encode & "\0")

func toArguments(terms: Terms): seq[int] =
  let fee = cast[array[2, int32]](terms.fee)
  @[int(fee[0]), int(fee[1]), terms.tribunal, terms.exchanges, nobody, nobody, int(rejectedAt)]

func invent(random: var Random; number: int): Terms =
  result = Terms(kind: random.pick(unlisted .. contractEnding),
                 fee: float(random.below(100) * [0, 1000, 30000, 90000, 300000][number mod 5]))
  if result.kind == onLoan: result.kind = asPlayerManager
  if number mod 5 == 0: result.tribunal = 1
  if number mod 9 == 0: result.tribunal = notTold
  if number mod 11 == 0: result.exchanges = -1 # he becomes the manager too

proc movePlayers(computer: Computer): seq[Note] =
  ## Let players go to other clubs, on loan and back again, or without a new club.
  let memory = computer.memory
  memory.write(withoutPagesAt, 1'u8)
  let game = memory.readGame
  var random = Random(state: 7)
  let clubs = toSeq(game.clubs.ids).filterIt(game.isReal(it) and not game.isNational(it))
  let wanted = toSeq(game.players.ids).filterIt(game.players[it].suitors > 0)
  result = @[]
  for number in 1 .. moveCount:
    let id = if number mod 2 == 0: wanted[random.below(wanted.len)]
             else: PlayerId(random.below(game.players.len))
    let owner = memory.readPlayer(id)
    var club = clubs[random.below(clubs.len)]
    if number mod 7 == 0 and game.clubs[owner.club.get].reserves.isSome:
      club = game.clubs[owner.club.get].reserves.get
    if owner.club == some(club) or owner.isOnLoan: continue
    let terms = random.invent(number)
    memory.prepareContract(float(100 * random.below(300)), 1998 + number mod 4, "")
    var what = $id & " to " & $club & ": " & $terms
    case number mod 6
    of 0:
      what = "the loan of " & what
      computer.call(lendAt, {eax: int(id), edx: int(club)})
      if number mod 12 == 0: computer.call(endLoanAt, {eax: int(id)})
      if number mod 18 == 0:
        computer.call(releaseAt, {eax: int(id), edx: int(game.freeTransfer.get)})
    of 1:
      what = "the release of " & what
      computer.call(releaseAt, {eax: int(id), edx: int(game.freeTransfer.get)})
    else:
      computer.call(transferAt, {eax: int(id), edx: int(club), ebx: ord(terms.kind)},
                    terms.toArguments)
    result.add Note(what: what, result: memory.readMarket)

proc finish(pair: Pair) =
  for player in [pair.original, pair.port]:
    for (start, size) in shownLast: zeroMem(player.computer.memory.place(start, size), size)
  pair.compareEverything

proc setDate(memory: OriginalMemory; day, month, year: int) =
  memory.write(dayAt, uint8(day))
  memory.write(monthAt, uint8(month))
  memory.write(yearAt, uint8(year - 1900))

proc offerExchange(memory: OriginalMemory; id: PlayerId; club: ClubId; count: int) =
  ## Make the talks that lead to a transfer in which the club gives some of its players too.
  var bid = Bid(club: club)
  for i in 0 ..< count: bid.exchanges.add Exchange(player: memory.readClub(club).squad[i].get)
  memory.writeDeals(@[Deal(player: id, bids: @[bid])])

proc setRecords(memory: OriginalMemory; id: ClubId) =
  ## Let a club, its country and the world have paid so much at most that each record can be broken.
  const (clubFee, nationalFee, worldFee) = (1e6, 6e6, 15e6)
  var club = memory.readClub(id)
  club.transferRecord = clubFee
  club.dearestPurchase.fee = clubFee / 2
  memory.writeClub(id, club)
  var nation = memory.readClub(club.nation.get)
  nation.transferRecord = nationalFee
  nation.dearestPurchase.fee = nationalFee / 2
  memory.writeClub(club.nation.get, nation)
  memory.writeDearestTransfer(FeeRecord(fee: worldFee))

proc putOnShortlist(memory: OriginalMemory; id: PlayerId; owner: ClubId) =
  ## Let a person want a player, and those who come after him in the list of all.
  var club = memory.readClub(owner)
  for i, place in club.shortlist.mpairs:
    place = ShortlistPlace(player: some(PlayerId(int(id) - 2 + i)), importance: 1 + i mod 2)
  memory.writeClub(owner, club)

func choose[T](random: var Random; list: seq[T]): T = list[random.below(list.len)]

proc inventMove(game: Game; own: ClubId; number: int; random: var Random):
               tuple[id: PlayerId, club: ClubId, terms: Terms] =
  ## A famous player or any other for the person's club, one of its own who leaves it, or one abroad
  ## where only the price can make it news.
  const abroadFees = [3.5e6, 4.5e6]
  let clubs = toSeq(game.clubs.ids).filterIt(game.isReal(it) and not game.isNational(it))
  result = (random.choose(toSeq(game.players.ids)), own, random.invent(number))
  case number mod 4
  of 0:
    result.id = game.clubs[own].squad[number div 4].get
    result.club = random.choose(clubs)
  of 1:
    result.id = random.choose(toSeq(game.players.ids).filterIt(game.players[it].reputation > 170))
  of 2:
    let abroad = clubs.filterIt(not game.isPlayed(it) and game.clubs[it].squadSize > 0)
    result.id = game.clubs[random.choose(abroad)].squad[0].get
    result.club = random.choose(abroad)
    result.terms.fee = abroadFees[number div 4 mod 2]
  else: discard
  if result.terms.tribunal == notTold: result.terms.tribunal = 0
  if number mod 3 == 0: result.terms.exchanges = 1 + number mod 2

proc tellHuman(day, month, year: int) =
  ## Let players change clubs, with every page that a person sees.
  const (count, fewestPages) = (40, 20)
  var pair = newPair(mainMenu)
  pair.ignoresAnswers = true
  let game = pair.original.computer.memory.readGame
  let own = toSeq(game.clubs.ids).filterIt(game.isLedByHuman(it))[0]
  var pages = 0
  var random = Random(state: 3)
  for number in 1 .. count:
    let (id, club, terms) = game.inventMove(own, number, random)
    if game.players[id].club == some(club): continue
    for player in [pair.original, pair.port]:
      let memory = player.computer.memory
      memory.setDate(day, month, year)
      memory.setRecords(club)
      if int(id) > 2: memory.putOnShortlist(id, own)
      memory.prepareContract(5000, 2000, rejections[number mod 4 mod 3])
      if terms.exchanges > 0: memory.offerExchange(id, club, terms.exchanges)
    let where = $id & " to " & $club & ": " & $terms
    var answer = pair.begin(transferAt, {eax: int(id), edx: int(club), ebx: ord(terms.kind)},
                            terms.toArguments, where)
    while answer.isNone:
      inc pages
      answer = pair.press(pair.original.controls[^1].number, where & ", page " & $pages)
    if pair.original.computer.memory.readMarket != pair.port.computer.memory.readMarket:
      raise newException(Mismatch, where & ": the market differs")
  if pages < fewestPages: raise newException(Mismatch, $pages & " pages")
  pair.finish

proc marksExchange(keptBugs: set[Bug]): bool =
  ## Does a player who is a part of the price get a career that tells of a tribunal?
  let player = restore(mainMenu, OriginalOptions(takesShortcuts: true, showsOwnPages: true,
                                                 keptBugs: keptBugs))
  let computer = player.computer
  let terms = Terms(kind: unlisted, fee: 50000, tribunal: notTold)
  computer.memory.prepareContract(5000, 2000, "")
  player.perform(proc () =
    computer.call(transferAt, {eax: 300, edx: 500, ebx: ord(terms.kind)}, terms.toArguments))
  result = computer.memory.read(lastTribunalAt, uint8) != 0
  player.original.close

suite "players who change clubs":
  for month in months:
    test "do so as in the original in " & month:
      let path = seasonFolder / month
      if fileExists(path):
        let pair = newPair(path)
        pair.doBoth(movePlayers)
        pair.compareEverything
      else: skip()
  for (day, month, year) in [(1, 8, 1997), (15, 1, 1998), (16, 1, 1998), (2, 4, 1998)]:
    test "are announced on " & $day & "/" & $month:
      tellHuman(day, month, year)
  test "do not have a tribunal in their careers that there was not":
    check marksExchange({exchangeByTribunal})
    check not marksExchange({})
