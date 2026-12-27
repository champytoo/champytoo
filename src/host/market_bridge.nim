## The transfer market of the computer's clubs, in the place of the original's.

import ../io/texts
import ../sim/[games, market, moves, planning_order, random, shopping, squad_planning]
import ../ui/display
import computer, guest_memory, layout, live_books, live_game, live_market, page_display,
    processor, stand_ins
export live_market

const
  planSquadAt* = 0x7E574'u32
  planAllSquadsAt* = 0x48504'u32 ## near the end of a season
  goShoppingAt* = 0x7BB28'u32 ## for a day. It first tells people of deadlines
  (shoppingAt, shoppingDoneAt) = (0x7BE11'u32, 0x7C57D'u32) ## the rest of it
  hasPlannedAt = 0x32'u32 ## of a club
  transferAt* = 0x86FE0'u32
  releaseAt* = 0x88528'u32
  lendAt* = 0x8827C'u32
  endLoanAt* = 0x88454'u32
  clubsPerPage = 20 ## A page about who is busy takes longer than a club does.
  notTold = -1 ## in place of whether a tribunal set the fee
  managerToo = -1 ## in place of the number of players in exchange

proc planSquads(live: LiveMarket) =
  live.computer.standInFor(planSquadAt, proc (computer: Computer; registers: Registers): int32 =
    let (club, plan) = (ClubId(registers.readShort(eax)), Plan(registers[edx] and 0xFF))
    live.change(proc (market: var Market; random: var Random) =
      market.planSquad(club, plan, live.outside.release, random)))

proc planAllSquads*(live: LiveMarket) =
  ## Let the clubs think about whom to sell, and then about whom to buy. The most attractive ones
  ## come first, and what they plan can change the others.
  let (computer, memory) = (live.computer, live.computer.memory)
  live.lookAgain
  var hasPlanned: seq[bool]
  for plan in whomToSell .. whomToBuy:
    var planned = 0
    hasPlanned = newSeq[bool](memory.countClubs)
    live.change(proc (market: var Market; random: var Random) =
      while (let club = market.nextToPlan(hasPlanned); club.isSome):
        if plan == whomToBuy and planned mod clubsPerPage == 0:
          computer.showBusy(Message(team: club.get, title: "Shortlisting"))
        inc planned
        market.planSquad(club.get, plan, live.outside.release, random)
        hasPlanned[int(club.get)] = true)
  for number, has in hasPlanned:
    memory.write(ClubId(number).placeOf.address + hasPlannedAt, int16(has))

proc shopAround(live: LiveMarket) =
  live.computer.standInForPart(shoppingAt, shoppingDoneAt, proc (computer: Computer) =
    live.change(proc (market: var Market; random: var Random) =
      market.shopAround(live.outside, random)))

proc readMove(computer: Computer; registers: Registers; market: Market): Move =
  ## Who goes where, and for what.
  let memory = computer.memory
  let stack = computer.processor[esp]
  let tribunal = memory.read(stack + 12, int8)
  let exchanges = memory.read(stack + 16, int8)
  result = Move(player: PlayerId(registers.readShort(eax)),
                newClub: ClubId(registers.readShort(edx)),
                kind: TransferKind(registers[ebx] and 0xFF), contract: memory.readSignedContract,
                fee: memory.read(stack + 4, float64), isByTribunal: tribunal > 0,
                exchanges: max(0, int(exchanges)), becomesManager: exchanges == managerToo,
                isSecret: tribunal == notTold)
  if result.isSecret: return
  result.rejected = memory.readText(memory.read(stack + 28, Address)).decode
  if exchanges > 0:
    let deal = market.deals[memory.read(stack + 20, int16)]
    for exchange in deal.bids[memory.read(stack + 24, int8)].exchanges:
      result.exchanged.add exchange.player

proc movePlayers(live: LiveMarket) =
  ## Let players change clubs, for good or on loan.
  template takeOver(listing: Address; count: int; action: untyped) =
    live.computer.standInFor(listing, stackArguments = count,
                             standIn = proc (computer {.inject.}: Computer;
                                             registers {.inject.}: Registers): int32 =
      let (player {.inject.}, club {.inject.}) = (PlayerId(registers.readShort(eax)),
                                                  ClubId(registers.readShort(edx)))
      live.change(proc (market {.inject.}: var Market; random {.inject.}: var Random) = action))
  takeOver(transferAt, 7):
    market.transfer(computer.readMove(registers, market), live.books, random)
  takeOver(releaseAt, 0): market.release(player, club, live.books)
  takeOver(lendAt, 0): market.lend(player, club, live.books, random)
  takeOver(endLoanAt, 0): market.endLoan(player, live.books)

proc runMarket*(live: LiveMarket) =
  ## Take over the market from now on.
  live.planSquads
  live.computer.standInFor(planAllSquadsAt, proc (computer: Computer;
                                                  registers: Registers): int32 =
    live.planAllSquads)
  live.shopAround
  live.movePlayers
