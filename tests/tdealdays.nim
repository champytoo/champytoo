## What becomes of bids from day to day, by the port's rules and the original's.

import std/[options, os, random, strutils, unittest]
import host/[computer, deals_bridge, fixes, guest_memory, layout, live_deals, live_game, original]
import sim/[deals, games, injuries, teams]
import pairs, player, states, walks

const
  otherClub = ClubId(700)
  bidders = [arsenal, chelsea, brentford, barcelona, otherClub]
  sellers = [arsenal, arsenal, chelsea, brentford, barcelona, barcelonaReserves, otherClub]
  daysPerTurn = 5
  mostClicks = 400
  weekdayAt = 0xA44970'u32.listed

  # Time goes on whenever somebody looks at it, and the original does so once more for each
  # transfer. Then comes the time of the last click.
  clocks = @[(tickCounter.toListed, 4), (0xA06060'u32, 4)]

type Market = object
  ## The random situations that a test begins with.
  memory: GuestMemory
  chance: Rand
  today: Date
  taken: seq[PlayerId] ## those who are in a deal already

proc pickPlayer(market: var Market; club: ClubId): PlayerId =
  ## Somebody of a club who is in no deal yet.
  while true:
    let team = market.memory.readClub(club)
    result = team.squad[market.chance.rand(team.squadSize - 1)].get
    if result notin market.taken: break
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
  pair.compareEverything(clocks)

suite "deals":
  for seed in 0 .. 5:
    test "go on from day to day as in the original, " & $seed:
      let pair = openMenu(openMarket(seed, 12))
      for day in 1 .. daysPerTurn:
        for player in [pair.original, pair.port]:
          player.computer.memory.write(weekdayAt, uint8((seed + day) mod 7 + 1))
        pair.walk(passDayOfDealsAt, [], 100 * seed + day, most = mostClicks)
      pair.compareEverything(clocks)

  test "let a manager look at a player before the last word":
    const (yes, factfile) = (1, 2)
    let pair = openMenu(agreeOnTransfer("Hanmer", otherClub, 500_000))
    pair.begin(passDayOfDealsAt, [], "the question")
    for control in [factfile, doneControl, yes, doneControl]:
      pair.press(control, "control " & $control)
    check pair.original.answer[].isSome
    pair.compareEverything(clocks)

  test "say who moves by the rules of the Bosman case":
    # The original began with these rules.
    check "Under the rules" notin askAboutFree({}).split('.')[0]
    check "Under the rules" in askAboutFree({cutBosmanNews}).split('.')[0]

  for month in ["1997-08", "1997-11", "1998-03", "1998-06"]:
    test "go on in a real season, " & month:
      if fileExists(seasonFolder / month): passMonth(month) else: skip()
