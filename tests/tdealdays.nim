## What becomes of bids from day to day, by the port's rules and the original's.

import std/[algorithm, math, options, os, random]
import host/[computer, deals_bridge, live_deals, live_game, original]
import original_saves/[addresses, original_memory, random_reader]
import sim/[bugs, deals, games, teams, worth]
import known_runs, match_days, pairs, player, random_deals, states, suites, walks

const
  daysPerTurn = 5
  mostClicks = 400
  weekdayAt = 0xA44970'u32.listed

const notCompared = timesOfDay & pointerScratch

proc openContest(turn: int): proc (memory: OriginalMemory) =
  ## Let clubs that are as good as each other offer much to the same players, so that little things
  ## decide.
  result = proc (memory: OriginalMemory) =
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

proc openSwaps(turn: int): proc (memory: OriginalMemory) =
  ## Let clubs of the computer be beaten in talks with others that want some of their players.
  result = proc (memory: OriginalMemory) =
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

proc findDearest(memory: OriginalMemory; club: ClubId): seq[(float, PlayerId)] =
  ## The players of a club with what they are worth to anybody, from the dearest on.
  let market = memory.openTrade
  var random = memory.readRandom
  let team = market.game.clubs[club]
  for member in team.squad[0 ..< team.squadSize]:
    let worth = market.estimateWorth(member.get, freeOnContractEnd, none(ClubId), random)
    result.add (worth, member.get)
  result.sort(proc (one, other: (float, PlayerId)): int = cmp(other[0], one[0]))

proc openPricey(turn: int): proc (memory: OriginalMemory) =
  ## Let clubs be about to buy for so much less or more than a player is worth that their
  ## boards just object, or just not.
  result = proc (memory: OriginalMemory) =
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

proc findPlayer(memory: OriginalMemory; club: ClubId; name: string): PlayerId =
  for id, player in memory.readGame.players:
    if player.club == some(club) and player.secondName == name: return id
  raise newException(ValueError, "nobody is called " & name)

proc agreeOnTransfer(name: string; seller: ClubId; value: float;
                     isForced = false): proc (memory: OriginalMemory) =
  ## Let nothing be missing but the signature of a player that Arsenal wants to have.
  result = proc (memory: OriginalMemory) =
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

proc askAboutFree(options: OriginalOptions): string =
  ## The page that asks before somebody comes from Barcelona without a fee.
  let player = restore(mainMenu, options)
  let computer = player.computer
  agreeOnTransfer("Ciric", barcelona, 0, isForced = true)(computer.memory)
  player.perform(proc () = computer.call(passDayOfDealsAt, []))
  computer.memory.readBytes(pageAt, pictureSize)

proc letLastDayCome(memory: OriginalMemory) =
  ## Let nobody change clubs after today, wherever it was still possible.
  let game = memory.readGame
  for id, club in game.clubs:
    if club.isNational and club.isTransferWindowOpen:
      var country = club
      country.bidInterval = 1
      memory.writeClub(id, country)

proc openLastDay(place: ClubId; seed: int): proc (memory: OriginalMemory) =
  ## The same deals as in other tests, on the last day for the clubs in the country of only one.
  result = proc (memory: OriginalMemory) =
    openMarket(seed, 25)(memory)
    let last = memory.readClub(place).nation
    for club in [arsenal, barcelona]:
      let id = memory.readClub(club).nation.get
      var country = memory.readClub(id)
      country.bidInterval = if last == some(id): 1 else: 2
      memory.writeClub(id, country)

proc passMonth(month: string) =
  ## Begin with the deals of the computer's clubs in a recorded season, where no person plays.
  const nobodyLeaves = 0xA44965'u32.listed
  var pair = newPair(seasonFolder / month, proc (memory: OriginalMemory) =
    memory.write(nobodyLeaves, 1'u8)
    if month == "1998-03": memory.letLastDayCome)
  pair.ignoresAnswers = true
  check pair.original.computer.memory.readDeals.len > 0
  for day in 1 .. daysPerTurn: pair.begin(passDayOfDealsAt, [], month & ", day " & $day)
  pair.compareEverything(notCompared)

suite "deals":
  for seed in 0 .. 13:
    comparedTest "go on from day to day as in the original, " & $seed:
      let pair = openMenu(openMarket(seed, 25))
      for day in 1 .. daysPerTurn:
        for player in pair.players:
          player.computer.memory.write(weekdayAt, uint8((seed + day) mod 7 + 1))
        pair.walk(passDayOfDealsAt, [], 100 * seed + day, most = mostClicks)
      pair.compareEverything(notCompared)

  comparedTest "have to end when the last day has come for one of the clubs":
    for turn, club in [arsenal, barcelona]:
      let pair = openMenu(openLastDay(club, turn))
      pair.walk(passDayOfDealsAt, [], turn, most = mostClicks)
      pair.compareEverything(notCompared)

  comparedTest "depend on what the boards think of the price":
    for turn in 0 .. 5:
      let pair = openMenu(openPricey(turn))
      pair.walk(passDayOfDealsAt, [], turn, most = mostClicks)
      pair.compareEverything(notCompared)

  comparedTest "let a club pay with players when it raises its bid":
    for turn in 0 .. 2:
      let pair = openMenu(openSwaps(turn))
      pair.walk(passDayOfDealsAt, [], turn, most = mostClicks)
      pair.compareEverything(notCompared)

  comparedTest "end with the club that the player likes most":
    for turn in 0 .. 2:
      let pair = openMenu(openContest(turn))
      pair.walk(passDayOfDealsAt, [], turn, most = mostClicks)
      pair.compareEverything(notCompared)

  comparedTest "let a manager look at a player before the last word":
    const (yes, factfile) = (1, 2)
    let pair = openMenu(agreeOnTransfer("Hanmer", otherClub, 500_000))
    pair.begin(passDayOfDealsAt, [], "the question")
    for control in [factfile, doneControl, yes, doneControl]:
      pair.press(control, "control " & $control)
    check pair.original.answer[].isSome
    pair.compareEverything(notCompared)

  test "say who moves by the rules of the Bosman case":
    # The original left out all that comes before.
    var whole = portToCompare
    whole.keptBugs.excl cutBosmanNews
    let page = askAboutFree(originalOnly)
    check page == askAboutFree(portToCompare)
    check page != askAboutFree(whole)

  for month in ["1997-08", "1997-11", "1998-03", "1998-06"]:
    comparedTest "go on in a real season, " & month:
      if fileExists(seasonFolder / month): passMonth(month) else: skip()
