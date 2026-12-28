## What a person decides about bids for their own players, on the port's pages and the original's.

import host/[computer, deals_bridge, live_deals, live_game, processor]
import original_saves/original_memory
import sim/[deals, games, named_values]
import pairs, player, suites, walks

proc addBids(turn: int): proc (memory: OriginalMemory) =
  ## Let a club bid for each player of Arsenal, in every way.
  result = proc (memory: OriginalMemory) =
    varyPlayers(arsenal, turn)(memory)
    let squad = memory.readClub(arsenal)
    let deals = memory.readDeals.len
    for i in 0 ..< squad.squadSize:
      let buyer = [chelsea, brentford, barcelona][i mod 3]
      var bid = openBid(buyer, unlisted.after(i mod 6), memory.readGame.today.get)
      bid.value = 750_000.0 * float(i * i)
      for place in 0 ..< i mod 4:
        bid.exchanges.add Exchange(player: memory.readClub(buyer).squad[3 * place + i mod 5].get,
                                   worth: 200_000)
      var deal = Deal(player: squad.squad[i].get, waits: [2, 3, 4])
      if i mod 5 == 4: deal.bids.add openBid(brentford, listed, bid.date)
      deal.bids.add bid
      memory.writeDeal(deals + i, deal)
      var player = memory.readPlayer(deal.player)
      if i mod 2 == 0: player.refusedOffer = 20_000_000
      memory.writePlayer(deal.player, player)

suite "a bid for a player of one's own":
  for turn in 0 .. 2:
    test "is decided about as in the original, " & $turn:
      let pair = openMenu(addBids(turn))
      for i, deal in pair.original.computer.memory.readDeals:
        pair.walk(decideAboutBidAt, {eax: i, edx: deal.bids.high, ebx: (i + turn) mod 3},
                  1000 * turn + i)
      pair.compareEverything
