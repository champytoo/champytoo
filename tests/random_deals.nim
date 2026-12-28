## Deals about players as they never were, to see what becomes of them.

import std/[options, random, sequtils]
import host/[live_deals, live_game]
import original_saves/original_memory
import sim/[games, named_values]
import sim/clubs/finances
import sim/players/injuries
import sim/transfers/deals
import walks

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
