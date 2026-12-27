## What becomes of bids from day to day, by the port's rules and the original's.

import std/[algorithm, math, options, os, random, sequtils, strutils]
import host/[computer, deals_bridge, fixes, guest_memory, layout, live_deals, live_game,
             live_random, original]
import sim/[deals, fixtures, games, injuries, teams, worth]
import sim/market as trade
import match_days, pairs, player, states, suites, walks

const
  otherClub = ClubId(700)
  bidders = [arsenal, chelsea, brentford, barcelona, otherClub]
  sellers = [arsenal, arsenal, chelsea, brentford, barcelona, barcelonaReserves, otherClub]
  daysPerTurn = 5
  mostClicks = 400
  weekdayAt = 0xA44970'u32.listed
  notCompared = timesOfDay & @[(videoWindow.toListed, 0x10000), (0xADFE58'u32, 0x120)]
    ## The screen, and what is known of the pointer there. The original looks at the mouse each time
    ## that it works out how good a club is. All pages were compared when they were shown.

type Market = object
  ## The random situations that a test begins with.
  memory: GuestMemory
  chance: Rand
  today: Date
  taken: seq[PlayerId] ## those who are in a deal already

proc pickPlayer(market: var Market; club: ClubId): PlayerId =
  ## Somebody of a club who is in no deal yet, or of a larger one if there is nobody left.
  let team = market.memory.readClub(club)
  let free = team.squad[0 ..< team.squadSize].mapIt(it.get).filterIt(it notin market.taken)
  if free.len == 0: return market.pickPlayer(arsenal)
  result = market.chance.sample(free)
  market.taken.add result

proc makeContract(market: var Market): Contract =
  let endYear = market.today.year + market.chance.rand(1 .. 5)
  Contract(wage: float(market.chance.rand(1 .. 200) * 100), joined: some(market.today),
           ends: some(Date(day: 30, month: 6, year: endYear)))

proc makeBid(market: var Market; club: ClubId): Bid =
  result = openBid(club, TransferKind(market.chance.rand(ord(high(TransferKind)))), market.today)
  result.answer = market.chance.sample([some(considered), some(accepted)])
  result.value = float(max(market.chance.rand(-15 .. 60), 0) * 50_000)
  result.isForced = market.chance.rand(4) == 0
  result.contract = some(market.makeContract)
  if result.kind < onLoan:
    for i in 1 .. market.chance.rand(-3 .. 2):
      result.exchanges.add Exchange(player: market.pickPlayer(club), worth: 100_000,
                                    contract: some(market.makeContract))

proc makeDeal(market: var Market): Deal =
  let seller = market.chance.sample(sellers)
  result = Deal(player: market.pickPlayer(seller),
                stage: market.chance.rand(clubDecides .. playerSigns),
                isUrgent: market.chance.rand(5) == 0)
  for wait in result.waits.mitems: wait = market.chance.rand(3)
  for club in bidders:
    if club != seller and market.chance.rand(2) == 0: result.bids.add market.makeBid(club)
  if result.bids.len == 0:
    result.bids.add market.makeBid(if seller == arsenal: chelsea else: arsenal)

proc varyPerson(market: var Market; id: PlayerId) =
  ## Let him be hurt, or from far away, or both.
  var player = market.memory.readPlayer(id)
  if market.chance.rand(4) == 0:
    player.nation = market.memory.readGame.specialNations[theBrazilians]
    player.caps = 0
  if market.chance.rand(3) == 0:
    player.injury = market.chance.rand(cold .. fracturedSkull)
    player.daysInjured = market.chance.rand(1 .. 60)
  market.memory.writePlayer(id, player)

proc openMarket(seed, count: int): proc (memory: GuestMemory) =
  ## Let there be so many deals of all kinds.
  result = proc (memory: GuestMemory) =
    memory.fillReserves(8)
    for i, club in bidders:
      varyPlayers(club, seed + i)(memory)
      if seed mod 2 == 0: memory.shrink(club, min(24, memory.readClub(club).squadSize))
    if seed mod 3 == 1: memory.appoint(chelsea, 1)
    var market = Market(memory: memory, chance: initRand(seed + 1),
                        today: memory.readGame.today.get)
    for number in 0 ..< count:
      let deal = market.makeDeal
      market.varyPerson(deal.player)
      memory.writeDeal(number, deal)

proc openContest(turn: int): proc (memory: GuestMemory) =
  ## Let clubs that are as good as each other offer much to the same players, so that little things
  ## decide.
  result = proc (memory: GuestMemory) =
    const (deals, room) = (20, 18)
    let rivals = [brentford, ClubId(604), ClubId(612), ClubId(616)]
    for club in rivals:
      memory.shrink(club, room)
      var team = memory.readClub(club)
      team.squadQuality = 100
      team.reputation = 12
      team.cash = 5_000_000
      memory.writeClub(club, team)
    var market = Market(memory: memory, chance: initRand(turn + 1),
                        today: memory.readGame.today.get)
    for number in 0 ..< deals:
      let id = memory.readClub(ClubId(ord(otherClub) + 1 + number div 10)).squad[number mod 10].get
      var player = memory.readPlayer(id)
      player.transferStatus = forSale
      player.wage = 5000
      memory.writePlayer(id, player)
      var deal = Deal(player: id, stage: playerSigns)
      for club in rivals:
        var bid = openBid(club, listed, market.today)
        bid.answer = some(accepted)
        bid.contract = some(market.makeContract)
        bid.contract.get.wage = player.wage * float(market.chance.rand(55 .. 80)) / 20
        deal.bids.add bid
      memory.writeDeal(number, deal)

proc openSwaps(turn: int): proc (memory: GuestMemory) =
  ## Let clubs of the computer be beaten in talks with others that want some of their players.
  result = proc (memory: GuestMemory) =
    const (deals, wanted) = (6, 8)
    let clubs = [brentford, ClubId(604), ClubId(612), ClubId(616)]
    let today = memory.readGame.today.get
    for i, club in clubs:
      var team = memory.readClub(club)
      let other = memory.readClub(clubs[(i + 1) mod clubs.len])
      for number in 0 ..< wanted:
        let id = other.squad[(number + turn) mod other.squadSize].get
        var player = memory.readPlayer(id)
        player.transferStatus = forSale
        memory.writePlayer(id, player)
        team.shortlist[number] = ShortlistPlace(player: some(id), importance: 1)
      memory.writeClub(club, team)
    for number in 0 ..< deals:
      let i = number mod clubs.len
      let id = memory.readClub(clubs[i]).squad[10 + number].get
      var deal = Deal(player: id, waits: [2, 2, 2])
      for (club, value) in [(clubs[(i + 1) mod clubs.len], 50_000.0), (arsenal, 200_000.0)]:
        var bid = openBid(club, listed, today)
        bid.value = value
        bid.answer = some(considered)
        deal.bids.add bid
      memory.writeDeal(number, deal)

proc findDearest(memory: GuestMemory; club: ClubId): seq[(float, PlayerId)] =
  ## The players of a club with what they are worth to anybody, from the dearest on.
  let market = trade.openMarket(memory.readGame, proc (date: Date; club: Option[ClubId]):
                                  seq[Fixture] = discard)
  var random = memory.readRandom
  let team = market.club(club)
  for member in team.squad[0 ..< team.squadSize]:
    let worth = market.estimateWorth(member.get, freeOnContractEnd, none(ClubId), random)
    result.add (worth, member.get)
  result.sort(proc (one, other: (float, PlayerId)): int = cmp(other[0], one[0]))

proc openPricey(turn: int): proc (memory: GuestMemory) =
  ## Let clubs be about to buy for so much less or more than a player is worth that their
  ## boards just object, or just not.
  result = proc (memory: GuestMemory) =
    const
      shares = [0.2, 0.48, 0.52, 1.95, 2.05, 3.0]
      perClub = 4
    let clubs = [arsenal, brentford, chelsea]
    if turn mod 2 == 0: memory.appoint(chelsea, 1)
    var market = Market(memory: memory, chance: initRand(turn), today: memory.readGame.today.get)
    var number = 0
    for i, seller in clubs:
      for (worth, id) in memory.findDearest(seller)[0 ..< perClub]:
        var bid = openBid(clubs[(i + 1 + number mod 2) mod 3], listed, market.today)
        bid.answer = some(accepted)
        bid.contract = some(market.makeContract)
        bid.contract.get.wage = 50_000
        bid.value = round(worth * shares[(number + turn) mod shares.len])
        memory.writeDeal(number, Deal(player: id, stage: playerSigns, bids: @[bid]))
        inc number
    for club in clubs:
      var team = memory.readClub(club)
      team.cash = 90_000_000
      memory.writeClub(club, team)

proc findPlayer(memory: GuestMemory; club: ClubId; name: string): PlayerId =
  for id, player in memory.readGame.players:
    if player.club == some(club) and player.secondName == name: return id
  raise newException(ValueError, "nobody is called " & name)

proc agreeOnTransfer(name: string; seller: ClubId; value: float;
                     isForced = false): proc (memory: GuestMemory) =
  ## Let nothing be missing but the signature of a player that Arsenal wants to have.
  result = proc (memory: GuestMemory) =
    memory.shrink(arsenal, 20)
    let today = memory.readGame.today.get
    let id = memory.findPlayer(seller, name)
    var player = memory.readPlayer(id)
    player.isContractOver = isForced
    player.transferStatus = forSale
    memory.writePlayer(id, player)
    var bid = openBid(arsenal, listed, today)
    bid.value = value
    bid.isForced = isForced
    bid.answer = some(accepted)
    bid.contract = some(Contract(wage: 60_000, joined: some(today),
                                 ends: some(Date(day: 30, month: 6, year: today.year + 3))))
    memory.writeDeal(0, Deal(player: id, stage: playerSigns, bids: @[bid]))

proc askAboutFree(keptBugs: set[Bug]): string =
  ## What the port asks before somebody comes from Barcelona without a fee.
  const wordsPlace = messagePlace + 0x100
  let port = restore(mainMenu, OriginalOptions(takesShortcuts: true, showsOwnPages: true,
                                               keptBugs: keptBugs))
  let computer = port.computer
  agreeOnTransfer("Ciric", barcelona, 0, isForced = true)(computer.memory)
  port.perform(proc () = computer.call(passDayOfDealsAt, []))
  computer.memory.readText(wordsPlace)

proc letLastDayCome(memory: GuestMemory) =
  ## Let nobody change clubs after today, wherever it was still possible.
  let game = memory.readGame
  for id, club in game.clubs:
    if club.isNational and club.isTransferWindowOpen:
      var country = club
      country.bidInterval = 1
      memory.writeClub(id, country)

proc passMonth(month: string) =
  ## Begin with the deals of the computer's clubs in a recorded season, where no person plays.
  const nobodyLeaves = 0xA44965'u32.listed
  var pair = newPair(seasonFolder / month, proc (memory: GuestMemory) =
    memory.write(nobodyLeaves, 1'u8)
    if month == "1998-03": memory.letLastDayCome)
  pair.ignoresAnswers = true
  check pair.original.computer.memory.readDeals.len > 0
  for day in 1 .. daysPerTurn: pair.begin(passDayOfDealsAt, [], month & ", day " & $day)
  pair.compareEverything(notCompared)

suite "deals":
  for seed in 0 .. 13:
    test "go on from day to day as in the original, " & $seed:
      let pair = openMenu(openMarket(seed, 25))
      for day in 1 .. daysPerTurn:
        for player in [pair.original, pair.port]:
          player.computer.memory.write(weekdayAt, uint8((seed + day) mod 7 + 1))
        pair.walk(passDayOfDealsAt, [], 100 * seed + day, most = mostClicks)
      pair.compareEverything(notCompared)

  test "depend on what the boards think of the price":
    for turn in 0 .. 5:
      let pair = openMenu(openPricey(turn))
      pair.walk(passDayOfDealsAt, [], turn, most = mostClicks)
      pair.compareEverything(notCompared)

  test "let a club pay with players when it raises its bid":
    for turn in 0 .. 2:
      let pair = openMenu(openSwaps(turn))
      pair.walk(passDayOfDealsAt, [], turn, most = mostClicks)
      pair.compareEverything(notCompared)

  test "end with the club that the player likes most":
    for turn in 0 .. 2:
      let pair = openMenu(openContest(turn))
      pair.walk(passDayOfDealsAt, [], turn, most = mostClicks)
      pair.compareEverything(notCompared)

  test "let a manager look at a player before the last word":
    const (yes, factfile) = (1, 2)
    let pair = openMenu(agreeOnTransfer("Hanmer", otherClub, 500_000))
    pair.begin(passDayOfDealsAt, [], "the question")
    for control in [factfile, doneControl, yes, doneControl]:
      pair.press(control, "control " & $control)
    check pair.original.answer[].isSome
    pair.compareEverything(notCompared)

  test "say who moves by the rules of the Bosman case":
    # The original began with these rules.
    check "Under the rules" notin askAboutFree({}).split('.')[0]
    check "Under the rules" in askAboutFree({cutBosmanNews}).split('.')[0]

  for month in ["1997-08", "1997-11", "1998-03", "1998-06"]:
    test "go on in a real season, " & month:
      if fileExists(seasonFolder / month): passMonth(month) else: skip()
