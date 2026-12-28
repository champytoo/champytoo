## What the port's pages for dealing with players need of the game in progress: they read and change
## it here, and ask the rules of the market.

import mode/market_office
import original_saves/[addresses, original_memory]
import sim/bugs
import computer, live_deals, live_market, live_random

type LiveOffice = ref object of MarketOffice
  live: LiveMarket

const isStopped = 0xA44961'u32.listed ## whether the days go by only when the player says so

proc newTransferOffice*(live: LiveMarket; keptBugs: set[Bug]): TransferOffice =
  LiveOffice(live: live, books: live.books, keepsCancelledOffers: keptCancelledOffers in keptBugs,
             cutsBosmanNews: cutBosmanNews in keptBugs,
             namesWrongClub: wrongExchangeClub in keptBugs)

template memory(office: LiveOffice): OriginalMemory = office.live.computer.memory

method consult(office: LiveOffice; rule: MarketRule) =
  office.live.open
  var random = office.memory.readRandom
  office.live.market.rule(random)
  office.memory.writeRandom(random)

method apply(office: LiveOffice; rule: MarketRule) = office.live.change(rule)

method readGame(office: LiveOffice): Game =
  office.live.open
  office.live.market.game

method look(office: LiveOffice) = office.live.open

method game(office: LiveOffice): lent Game = office.live.market.game

method storePlayer(office: LiveOffice; id: PlayerId; player: Player) =
  office.live.store(id, player)

method storeClub(office: LiveOffice; id: ClubId; club: Club) =
  office.live.store(id, club)

method readDeals(office: LiveOffice): seq[Deal] = office.memory.readDeals

method storeDeal(office: LiveOffice; number: int; deal: Deal) =
  office.memory.writeDeal(number, deal)

method readDeal(office: LiveOffice; number: int): Deal = office.memory.readDeal(number)

method countDeals(office: LiveOffice): int = office.memory.countDeals

method dropFinishedBids(office: LiveOffice; deal: int): bool = office.memory.dropFinishedBids(deal)

method readRandom(office: LiveOffice): Random = office.memory.readRandom

method storeRandom(office: LiveOffice; random: Random) = office.memory.writeRandom(random)

method storeUnhappiness(office: LiveOffice; player: PlayerId) = office.live.storeWishes(player)

method stopGoingOn(office: LiveOffice) = office.memory.write(isStopped, 1'u8)
