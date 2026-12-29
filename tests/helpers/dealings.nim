## Deals about players on the pages of a world and of the original: usual ones, random ones and hard
## ones.

import std/[algorithm, math, options, random, sequtils]
import known_runs, original_alone, pairs, player, states, walks, world_days
import ../host/[addresses, computer, live_game, processor, slots]
import original_saves/[original_memory, world_reader]
import play/[doors, whole_game]
import play/days/everybody
import play/teams/[opened_pages, team_pages]
import play/transfers/[bidding, market_days, trade]
import sim/[games, lists, teams]
import sim/clubs/finances
import sim/players/injuries
import sim/teams/squads
import sim/transfers/[deals, worth]
from sim/bugs import pageBugs

# --- Dealings ---
# People who deal with players, on the pages of a world and on the original's.

type Dealing* = object
  ## A day on which people deal with players.
  days*: WorldDays
  doors*: Doors
  people*: People

const
  decideAboutOwnAt = 0x7D4A4'u32
  decideAboutOtherAt = 0x7C708'u32

proc newDealing*(prepare: proc (memory: OriginalMemory) = nil;
                 path = mainMenu.makePath): Dealing =
  let days = newWorldDays(path, prepare)
  if not isAlone(): days.hosted.wasteNoLuck
  let (world, doors) = (days.world, newDoors())
  let people = newPeople(world, days.display, pageBugs)
  doors.connect(people)
  let teamPages = world.newTeamPages(days.display, doors, pageBugs)
  doors.openPlayer = proc (player: PlayerId) = teamPages.showPlayer(player)
  days.openBy(doors)
  Dealing(days: days, doors: doors, people: people)

template game*(dealing: Dealing): untyped = dealing.days.world.game

template deals*(dealing: Dealing): untyped = dealing.days.world.deals

proc readWorld*(prepare: proc (memory: OriginalMemory)): World =
  ## A world on its first day, but for what `prepare` changes.
  let start = restoreFrom(mainMenu.makePath)
  prepare(start.computer.memory)
  result = start.computer.readWorld
  start.close

proc listSquad*(dealing: Dealing; team: ClubId): seq[PlayerId] =
  toSeq(dealing.game.clubs[team].squadPlayers)

proc finish*(dealing: Dealing; where: string) =
  ## Compare the games, and leave both.
  dealing.days.compareWorlds(where)
  dealing.days.close

proc decideAboutOwn*(dealing: Dealing; id: PlayerId; where: string;
                     walk: proc (pages: Pair)) =
  ## Let the manager of a player open the page of what can be done with him.
  let computer = dealing.days.hosted
  dealing.days.walkStep(where, proc () = discard computer.call(decideAboutOwnAt, {eax: int(id)}),
                        proc () = dealing.doors.decideAboutOwn(id), walk)

proc approach*(dealing: Dealing; id: PlayerId; team: ClubId; where: string;
               walk: proc (pages: Pair)) =
  ## Let the manager of a team open the page of what can be done to get a player.
  let computer = dealing.days.hosted
  dealing.days.walkStep(where, proc () =
    discard computer.call(decideAboutOtherAt, {eax: int(id), edx: int(team)}),
    proc () = dealing.doors.decideAboutOther(id, team), walk)

proc forgetDeals*(dealing: Dealing; left: int) =
  ## Let nobody be in talks about too many players.
  dealing.deals.setLen(left)
  if not isAlone(): dealing.days.hosted.memory.write(dealCountAt, int16(left))

proc walkOn*(where: string; seed: int; first = -1): proc (pages: Pair) =
  ## Somebody who clicks here and there, but may know what to click `first`.
  result = proc (pages: Pair) = pages.walkOn(seed, where, first)

proc openTrade(dealing: Dealing): Trade =
  ## Where all clubs are known as they are now.
  result = dealing.people.newTrade
  result.look

proc decideAboutBid*(dealing: Dealing; place: BidPlace; moment: BidMoment; where: string;
                     walk: proc (pages: Pair)) =
  ## Let the manager of a player decide about a bid for him.
  let (computer, display) = (dealing.days.hosted, dealing.days.display)
  dealing.days.walkStep(where, proc () = discard computer.call(askHumanAt, {
    eax: place.deal, edx: place.bid, ebx: ord(moment)}),
    proc () = display.decideAboutBid(dealing.openTrade, place, moment), walk)

proc answerBid*(dealing: Dealing; place: BidPlace; moment: BidMoment; where: string;
                walk: proc (pages: Pair)) =
  ## The same for a club that the computer leads.
  let (computer, display) = (dealing.days.hosted, dealing.days.display)
  dealing.days.walkStep(where, proc () = discard computer.call(answerBidAt, {
    eax: place.deal, edx: place.bid, ebx: ord(moment)}),
    proc () = display.letClubAnswer(dealing.openTrade, place, moment), walk)

proc goOnByThemselves*(dealing: Dealing) =
  ## Let the days go by without a click again.
  dealing.days.world.plan.waitsForPlayer = false
  if not isAlone(): dealing.days.hosted.memory.write(waitsForPlayerAt, 0'u8)

proc compareWaiting*(dealing: Dealing; where: string) =
  ## Do the days wait for a click now, in both or in none?
  let isWaiting = dealing.days.world.plan.waitsForPlayer
  note(ord(isWaiting))
  if isAlone(): return
  if isWaiting != (dealing.days.hosted.memory.read(waitsForPlayerAt, uint8) != 0):
    raise newException(Mismatch, where & ": the days go on only in one of them")

proc goOnWithTalks*(dealing: Dealing; where: string; walk: proc (pages: Pair)) =
  ## Let everybody who takes part in a deal go on with it for a day.
  let (computer, doors) = (dealing.days.hosted, dealing.doors)
  dealing.days.walkStep(where, proc () = discard computer.call(goOnWithTalksAt, noRegisters),
                        proc () = doors.whileDealing: dealing.people.letTalksGoOn, walk)

proc goOnWithTalks*(dealing: Dealing; seed: int) =
  ## The same with somebody who clicks here and there.
  const mostClicks = 400
  let where = "talks " & $seed
  dealing.goOnWithTalks(where, proc (pages: Pair) = pages.walkOn(seed, where, most = mostClicks))

# --- Random deals ---
# Deals about players as they never were, to see what becomes of them.

const
  otherClub* = ClubId(700)
  bidders = [arsenal, chelsea, brentford, barcelona, otherClub]
  sellers = [arsenal, arsenal, chelsea, brentford, barcelona, barcelonaReserves, otherClub]

type Market* = object
  ## The random situations that a test begins with.
  memory*: OriginalMemory
  chance*: Rand
  today*: Date
  taken: seq[PlayerId] ## those who are in a deal already

proc pickPlayer(market: var Market; club: ClubId): PlayerId =
  ## Somebody of a club who is in no deal yet, or of a larger one if there is nobody left.
  let team = market.memory.readClub(club)
  let free = team.squad[0 ..< team.squadSize].mapIt(it.get).filterIt(it notin market.taken)
  if free.len == 0: return market.pickPlayer(arsenal)
  result = market.chance.sample(free)
  market.taken.add result

proc makeContract*(market: var Market): Contract =
  let endYear = market.today.year + market.chance.rand(1 .. 5)
  Contract(wage: float(market.chance.rand(1 .. 200) * 100), joined: some(market.today),
           ends: some(Date(day: 30, month: 6, year: endYear)))

proc makeBid(market: var Market; club: ClubId): Bid =
  result = openBid(club, unlisted.after(market.chance.rand(ord(high(TransferKind)))), market.today)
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

proc spendMoney*(memory: OriginalMemory) =
  ## Let Chelsea be about to buy somebody from Brentford for nearly all the money that they have.
  var market = Market(memory: memory, today: memory.readGame.today.get)
  var bid = openBid(chelsea, unlisted, market.today)
  bid.answer = some(accepted)
  bid.isForced = true # so that the board has nothing against it
  bid.value = memory.readClub(chelsea).countFunds * 0.9
  bid.contract = some(Contract(wage: 50_000, joined: some(market.today),
                               ends: some(Date(day: 30, month: 6, year: market.today.year + 3))))
  let player = memory.readClub(brentford).squad[0].get
  memory.writeDeal(0, Deal(player: player, stage: playerSigns, bids: @[bid]))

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

proc openMarket*(seed, count: int): proc (memory: OriginalMemory) =
  ## Let there be so many deals of all kinds.
  result = proc (memory: OriginalMemory) =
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

# --- Hard deals ---
# Deals about players in which little things decide.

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
    var market = Market(memory: memory, chance: initRand(turn),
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
