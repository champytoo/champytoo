## Deals about players in which little things decide.

import std/[algorithm, math, options, random]
import host/[live_deals, live_game]
import original_saves/[original_memory, random_reader]
import sim/[games, teams]
import sim/transfers/[deals, worth]
import random_deals, walks

proc openContest*(turn: int): proc (memory: OriginalMemory) =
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
    var market = random_deals.Market(memory: memory, chance: initRand(turn + 1),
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

proc openSwaps*(turn: int): proc (memory: OriginalMemory) =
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

proc openPricey*(turn: int): proc (memory: OriginalMemory) =
  ## Let clubs be about to buy for so much less or more than a player is worth that their
  ## boards just object, or just not.
  result = proc (memory: OriginalMemory) =
    const
      shares = [0.2, 0.48, 0.52, 1.95, 2.05, 3.0]
      perClub = 4
    let clubs = [arsenal, brentford, chelsea]
    if turn mod 2 == 0: memory.appoint(chelsea, 1)
    var market = random_deals.Market(memory: memory, chance: initRand(turn),
                                     today: memory.readGame.today.get)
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

proc findPlayer*(memory: OriginalMemory; club: ClubId; name: string): PlayerId =
  for id, player in memory.readGame.players:
    if player.club == some(club) and player.secondName == name: return id
  raise newException(ValueError, "nobody is called " & name)

proc agreeOnTransfer*(name: string; seller: ClubId; value: float;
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

proc letLastDayCome*(memory: OriginalMemory) =
  ## Let nobody change clubs after today, wherever it was still possible.
  let game = memory.readGame
  for id, club in game.clubs:
    if club.isNational and club.isTransferWindowOpen:
      var country = club
      country.bidInterval = 1
      memory.writeClub(id, country)

proc openLastDay*(place: ClubId; seed: int): proc (memory: OriginalMemory) =
  ## The same deals as in other tests, on the last day for the clubs in the country of only one.
  result = proc (memory: OriginalMemory) =
    openMarket(seed, 25)(memory)
    let last = memory.readClub(place).nation
    for club in [arsenal, barcelona]:
      let id = memory.readClub(club).nation.get
      var country = memory.readClub(id)
      country.bidInterval = if last == some(id): 1 else: 2
      memory.writeClub(id, country)
