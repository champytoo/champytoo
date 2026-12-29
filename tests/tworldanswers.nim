## What clubs and people say to bids for their players, in a world and in the original.

import std/[algorithm, options]
import dealings, known_runs, pairs, person_story, suites, walks
import host/[live_deals, live_game]
import original_saves/[original_memory, world_reader]
import sim/[games, lists]
import sim/transfers/[deals, worth]
import ui/[letters, national_squads, page_parts]
from player import controlNumbers

from ui/player as player_page import PlayerAction

const
  seller = brentford
  moments = 3 ## at which a bid is answered

func judge(memory: OriginalMemory; id: PlayerId): float =
  ## What he is worth to anybody.
  var random = memory.readRandom
  memory.openTrade.estimateWorth(id, freeOnContractEnd, none(ClubId), random)

proc bidForBrentford(turn: int): proc (memory: OriginalMemory) =
  ## Let there be a bid for each player of a club, in every way: of a person, or of another club
  ## while a person has the player on the shortlist, or while nobody cares.
  result = proc (memory: OriginalMemory) =
    const shares = [0.05, 0.6, 0.95, 1.4]
    varyPlayers(seller, turn)(memory)
    let squad = memory.readClub(seller)
    let today = memory.readGame.today.get
    var team = memory.readClub(arsenal)
    for i in 0 ..< squad.squadSize:
      let id = squad.squad[i].get
      let buyer = if (i + turn) mod 3 == 0: arsenal else: chelsea
      if i mod 3 == 1 and i div 3 < team.shortlist.len:
        team.shortlist[i div 3] = ShortlistPlace(player: some(id), importance: 1)
      var player = memory.readPlayer(id)
      if i mod 4 == 3: player.contractEnds = some(Date(day: 30, month: 6, year: today.year - 1))
      memory.writePlayer(id, player)
      var bid = openBid(buyer, unlisted.after(i mod 6), today)
      bid.value = float(int(memory.judge(id) * shares[(i + turn) mod shares.len]))
      if i mod 5 == 0:
        bid.exchanges.add Exchange(player: memory.readClub(buyer).squad[i mod 7].get,
                                   worth: 100_000)
      memory.writeDeal(i, Deal(player: id, waits: [2, 3, 4], bids: @[bid]))
    memory.writeClub(arsenal, team)

proc wantForCountry(deal: int): proc (memory: OriginalMemory) =
  ## Let the player of a deal be only on the shortlist of a country that a person leads.
  result = proc (memory: OriginalMemory) =
    bidForBrentford(0)(memory)
    let id = memory.readDeals[deal].player
    let country = memory.readPlayer(id).nation.get
    var (club, team) = (memory.readClub(arsenal), memory.readClub(country))
    for place in club.shortlist.mitems: place.player = none(PlayerId)
    team.shortlist[0] = ShortlistPlace(player: some(id), importance: 1)
    memory.writeClub(arsenal, club)
    memory.writeClub(country, team)
    memory.giveCountry(country, club.manager.get)

proc bidForArsenal(turn: int): proc (memory: OriginalMemory) =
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

suite "the answers to bids in a world":
  for turn in 0 .. 5:
    comparedTest "are those of the original's clubs, " & $turn:
      let dealing = newDealing(bidForBrentford(turn))
      for i in 0 .. dealing.deals.high:
        let where = "bid " & $i
        dealing.goOnByThemselves
        dealing.answerBid(BidPlace(deal: i), newBid.after((i div 2 + turn) mod moments), where,
                          walkOn(where, 1000 * turn + i))
        dealing.compareWaiting(where)
      dealing.finish("turn " & $turn)

  for turn in 0 .. 2:
    comparedTest "are for a person to decide as in the original, " & $turn:
      let dealing = newDealing(bidForArsenal(turn))
      for i in 0 .. dealing.deals.high:
        let where = "bid " & $i
        dealing.decideAboutBid(BidPlace(deal: i, bid: dealing.deals[i].bids.high),
                               newBid.after((i + turn) mod moments), where,
                               walkOn(where, 1000 * turn + i))
      dealing.finish("turn " & $turn)

  comparedTest "are told by the name of the country again, if its person takes interest again":
    const (wanted, factfile) = (1, 0)
    let dealing = newDealing(wantForCountry(wanted))
    dealing.answerBid(BidPlace(deal: wanted), newBid, "the news", proc (pages: Pair) =
      for (action, answer) in [(takeOffShortlist, yesTarget), (addToShortlist, doneTarget)]:
        pages.press(factfile, $action & ", the player")
        pages.press(ord(PlayerAction.callUp), $action & ", what can be done")
        for number in [ord(action), answer]: pages.press(number, $action)
        while pages.port.controlNumbers.sorted != @[factfile, doneTarget]:
          pages.press(doneTarget, $action & ", back")
      pages.press(doneTarget, "read"))
    dealing.finish("the country")
