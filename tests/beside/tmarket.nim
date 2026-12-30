## The transfer market, against the original's.

import std/[options, os, sequtils, strutils]
import helpers/[differences, pairs, player, states, suites]
import host/[addresses, computer, live_game, live_market, original, processor]
import io/[layouts, records, texts]
import original_saves/[game_reader, original_memory]
import sim/[bugs, games, random, teams]
import sim/players/reports
import sim/transfers/[joining, market, moves, scouts, transfer_windows, wages, worth]
import ui/player_news

# --- The market of the computer's clubs ---
# The transfer market of the computer's clubs, against the original's.

const
  (complaintAt, adviceAt) = (0x8143C'u32, 0x93144'u32)
  acceptanceAt = 0x8E8EC'u32
  (mostPart, wholePart) = (130, 100.0) ## of the wage that he wants
  anyClub = -1
  firstRefusal = 2
  quietAnswer = 0xFF ## when a player does not complain, but is less happy
  months = ["1997-08", "1998-01", "1998-06"] ## as recorded by `season`
  playerStep = 3
  (playedStep, otherStep, planCount) = (5, 200, 3)
  clubStep = 89

type Asking = object
  ## A player and a club, and both ways to ask about them.
  computer: Computer
  live: LiveMarket
  player: PlayerId
  club: ClubId
  before: Random ## the generator, before anybody is asked

proc expect[T](asking: Asking; what: string; found, expected: T) =
  if found != expected:
    raise newException(Mismatch, "$1 of player $2 for club $3: $4, not $5".format(
      what, asking.player, asking.club, found, expected))

template compare(asking: Asking; what: string; original, rule: untyped) =
  ## Compare what a rule says and draws with what the original does. The rule finds its generator in
  ## `random`.
  block:
    asking.computer.memory.writeRandom(asking.before)
    let expected = original
    var random {.inject.} = asking.before
    template market: untyped {.inject, used.} = asking.live.market
    asking.expect(what, rule, expected)
    asking.expect(what & ": random numbers", random, asking.computer.memory.readRandom)

proc ask(asking: Asking; listing: Address; registers: openArray[(Register, int)];
         stack: varargs[int]): int =
  ## Call a routine of the original that answers with a byte.
  asking.computer.call(listing, registers, stack) and 0xFF

func toNumber[T: enum](answer: Option[T]; first = 1): int =
  ## How the original counts the answers of a rule that mostly has nothing to say.
  if answer.isSome: ord(answer.get) + first else: 0

proc compareMoney(asking: Asking) =
  ## What a player is worth, wants and gets.
  let (id, club) = (asking.player, asking.club)
  for kind in WorthOf:
    for buyer in [none(ClubId), some(club)]:
      asking.compare($kind,
                     asking.computer.callForFraction(worthAt, {eax: int(id), edx: ord(kind),
                       ebx: (if buyer.isSome: int(buyer.get) else: anyClub)}),
                     market.estimateWorth(id, kind, buyer, random))
  asking.compare("the wage",
                 asking.computer.callForFraction(wageAt, {eax: int(id), edx: int(club)}),
                 market.demandWage(id, club))
  for payer in [club, asking.live.market.player(id).club.get]:
    if asking.live.market[payer].country.isSome:
      asking.compare("the highest wage",
                     asking.computer.callForFraction(wageLimitAt, {eax: int(payer), edx: int(id)}),
                     market.limitWage(id, payer, random))

proc readDemand(computer: Computer): Contract =
  ## The contract that the original has worked out last.
  let place = computer.memory.place(demandAt, contractSize)
  openRecord(place, contractSize, isWriting = false).exchange(result)

proc compareContracts(asking: Asking) =
  ## What contract he wants, and whether he would sign for a little less.
  let (id, club) = (asking.player, asking.club)
  for outlook in Outlook:
    asking.computer.call(demandContractAt, {eax: int(id), edx: int(club),
                                             ebx: ord(outlook) + 1, ecx: 0})
    let wanted = asking.computer.readDemand
    asking.compare("the contract", (wanted.wage, wanted.ends, wanted.bonuses, wanted.clauses),
                   (let wish = market.demandContract(id, club, outlook);
                    (wish.wage, wish.ends, wish.bonuses, wish.clauses)))
    var offer = wanted
    offer.wage = wanted.wage * float(int(id) mod mostPart) / wholePart
    inc offer.ends.get.year, int(id) mod 3 - 1
    let wage = cast[array[2, int32]](offer.wage)
    asking.compare("the answer to an offer",
                   asking.ask(acceptanceAt, {eax: int(id), edx: int(club)}, int(wage[0]),
                              int(wage[1]), offer.ends.get.year - firstYear, ord(outlook) + 1),
                   ord(market.acceptsContract(id, club, offer, outlook)))

proc compareMinds(asking: Asking) =
  ## Whether a club lets a player go, and whether he wants to.
  let (id, club) = (asking.player, asking.club)
  let owner = asking.live.market.player(id).club.get
  for isLoan in [false, true]:
    asking.compare("the refusal, loan " & $isLoan,
                   asking.ask(refusalAt, {eax: int(owner), edx: int(id), ebx: int(club),
                                          ecx: ord(isLoan)}, 0, 0),
                   market.findRefusal(Enquiry(player: id, buyer: club, isLoan: isLoan),
                                      random).toNumber(firstRefusal))
    for (isDesperate, countsSettled) in [(false, false), (true, false), (false, true)]:
      asking.compare("the reluctance, loan $1, desperate $2, settled $3".format(
                       isLoan, isDesperate, countsSettled),
                     asking.ask(reluctanceAt, {eax: int(id), edx: int(club), ebx: 0,
                                               ecx: ord(isLoan)}, ord(isDesperate),
                                ord(countsSettled)),
                     market.findReluctance(Invitation(player: id, buyer: club, isLoan: isLoan,
                       isDesperate: isDesperate, countsSettled: countsSettled)).toNumber)
  for scout in 0 ..< scoutCount:
    asking.compare("the advice of scout " & $scout,
                   asking.ask(adviceAt, {eax: int(club), edx: scout, ebx: int(id)}),
                   market.askScout(club, scout, id).toNumber)

func countComplaint(complaint: Option[Complaint]): int =
  ## How the original counts them.
  if complaint.isNone: return 0
  case complaint.get
  of wantsOtherClub, wantsBiggerClub: 1
  of wantsToPlay: 2
  of wantsContract: 3
  of dislikesPrice: 4

func findSome(market: var Market; id: PlayerId; withQuiet: bool; random: var Random):
              Option[Complaint] =
  if withQuiet: market.findGrief(id, random) else: market.findComplaint(id, random)

proc compareComplaint(asking: Asking) =
  ## What he complains about. It can make him less happy. Of every other player, also what he keeps
  ## quiet about.
  const aboutPrice = 4
  let id = asking.player
  let withQuiet = int(id) mod (2 * playerStep) == 0
  if not asking.live.market[asking.live.market.player(id).club.get].isReal: return
  var complaint: Option[Complaint]
  func count(answer: int): int =
    if answer != quietAnswer: answer elif withQuiet: aboutPrice else: 0
  asking.compare("the complaint", asking.ask(complaintAt, {eax: int(id), edx: 0}).count,
                 (complaint = market.findSome(id, withQuiet, random); complaint.countComplaint))
  if complaint.isSome:
    asking.expect("the words of it",
                  asking.live.market.player(id).summarizeComplaint(complaint.get),
                  asking.computer.memory.readText(complaintTextAt).decode)
  asking.expect("the morale", asking.live.market.player(id).morale,
                asking.computer.memory.readPlayer(id).morale)

proc compareRules(computer: Computer) =
  let live = computer.openLiveMarket
  let clubs = live.market.game.clubs.len
  for number in countup(0, live.market.game.players.len - 1, playerStep):
    let club = ClubId(number * clubStep mod clubs)
    if not live.market[club].isReal or live.market.club(club).isNational: continue
    let asking = Asking(computer: computer, live: live, player: PlayerId(number), club: club,
                        before: Random(state: uint32(number)))
    asking.compareMoney
    asking.compareContracts
    asking.compareMinds
    asking.compareComplaint

proc checkRules(snapshot: string) =
  let player = restoreFrom(snapshot, originalOnly)
  let computer = player.computer
  player.perform(proc () = computer.compareRules)
  player.original.close

proc planAll(computer: Computer): seq[Note] =
  ## Let many clubs think about their squads, and the stand-in for no club at all, which the
  ## original asks too.
  let market = computer.openLiveMarket.market
  result = @[]
  for number in 0 ..< market.game.clubs.len:
    let club = ClubId(number)
    if market.club(club).isNational or
        not market[club].isReal and some(club) != market.game.freeTransfer:
      continue
    if number mod (if market[club].isPlayed: playedStep else: otherStep) != 0: continue
    computer.call(planSquadAt, {eax: number, edx: number div playedStep mod planCount})
    result.add Note(what: "club " & $number, result: computer.memory.readBytes(
      clubsAt + uint32(number * clubSize), clubSize) & computer.memory.readBytes(randomAt, 4))

proc checkPlans(snapshot: string) =
  let pair = newPair(snapshot)
  pair.doBoth(planAll)
  pair.compareEverything

suite "the transfer market":
  for month in months:
    let path = stateFolder / "season" / month
    test "plans the squads of clubs as in the original in " & month:
      if fileExists(path): checkPlans(path) else: skip()
    test "follows the original's rules in " & month:
      if fileExists(path): checkRules(path) else: skip()

# --- Moves ---
# Players who change clubs, against the original.

const
  monthsWithMoves = ["1997-08", "1998-01", "1998-04", "1998-06"] ## as recorded by `season`
  moveCount = 60 ## in a month
  rejectedAt = messagePlace
  marketParts = [(0xF6ED8'u32, 4), (0xA3AF24'u32, 4), (0xF9850'u32, 4000 * 0x15),
                 (0x585260'u32, 1500 * 0x5BA), (0x1F3DE0'u32, 8000 * 0x168),
                 (0x19DB78'u32, 30 * 24), (0xA433A8'u32, 0x19)]
    ## the random numbers, how many deals and transfers there are, the transfers, the clubs, the
    ## players, the last career that was looked at and the dearest transfer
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
  memory.write(isSilentAt, 1'u8)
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
  for player in [pair.original, pair.ours]:
    for (start, size) in shownLast: zeroMem(player.computer.memory.place(start, size), size)
  pair.compareEverything

proc setDate(memory: OriginalMemory; day, month, year: int) =
  memory.write(todaysDayAt, uint8(day))
  memory.write(todaysMonthAt, uint8(month))
  memory.write(todaysYearAt, uint8(year - 1900))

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
               tuple[id: PlayerId; club: ClubId; terms: Terms] =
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
    for player in [pair.original, pair.ours]:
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
    if pair.original.computer.memory.readMarket != pair.ours.computer.memory.readMarket:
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
  for month in monthsWithMoves:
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

# --- When players may move ---
# Until when players may change clubs, by ChampyToo's rules and the original's.

const
  countBidIntervalAt = 0x81A5C'u32
  daysAhead = 14 ## the original looks as far as that

  countries = 30 ## enough of them, with all that have a rule of their own
  daysPerMonth = 31

proc setToday(memory: OriginalMemory; date: Date) =
  const places = [0xA4496C'u32, 0xA4496E'u32, 0xA4496F'u32]
  for i, number in [date.day, date.month, date.year - firstYear]:
    memory.write(places[i].listed, uint8(number))

proc compareIntervals(computer: Computer) =
  ## Ask on some days of a month about each country, for the time that follows.
  var game = computer.memory.readGame
  var nations = game.leagues.toSeq.mapIt(it.nations[0])
  for id, club in game.clubs:
    if club.continent.isSome and nations.len < countries: nations.add id
  var today = game.today.get
  for day in 1 .. daysPerMonth:
    if day mod 5 == 1:
      computer.memory.setToday(today)
      var date = today
      for ahead in 0 .. daysAhead:
        for id in nations:
          let interval = computer.call(countBidIntervalAt, {
            eax: int(id), edx: date.day, ebx: date.month, ecx: date.year - firstYear})
          let found = game.countBidInterval(id, date, today)
          if (interval and 0xFF) != found:
            raise newException(Mismatch, game.clubs[id].englishLongName & " on " & $date & " at " &
                               $today & ": " & $found & " days, not " & $(interval and 0xFF))
        date = date.dayAfter
    today = today.dayAfter

proc compareMonth(path: string) =
  let start = restoreFrom(path, originalOnly)
  start.perform(proc () = compareIntervals(start.computer))
  start.close

suite "the days between two bids":
  for month in ["1997-07", "1997-08", "1997-09", "1997-10", "1997-12", "1998-01", "1998-02",
                "1998-03", "1998-05", "1998-06", "1998-07", "1998-08"]:
    test "are the original's, " & month:
      let path = if month == "1997-07": mainMenu.makePath else: seasonFolder / month
      if fileExists(path): compareMonth(path) else: skip()
