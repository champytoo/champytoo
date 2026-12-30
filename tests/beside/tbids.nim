## Bids for players, the answers to them, and what people decide about their own, against the
## original.

import std/[algorithm, options, sequtils]
import helpers/[dealings, displays, known_runs, led_years, pairs, suites, walks, world_days]
import host/[addresses, live_game]
import original_saves/[original_memory, world_reader]
import play/days/everybody
import play/transfers/[other_player, trade]
import sim/[games, lists]
import sim/transfers/[contracts, deals, player_choices, worth]
import ui/[letters, national_squads, page_parts]
from helpers/player import controlNumbers, doneControl, has
from sim/bugs import allBugs

# --- Bids ---
# Bids for players of other clubs, in a world and in the original.

const
  buyControl = 0
  loanControl = 1
  (adjustControl, moreControl) = (3, 4)

proc addBusiness(memory: OriginalMemory) =
  ## Let Arsenal have many plans already, so that not all is possible any more.
  let today = memory.readGame.today.get
  let squad = memory.readClub(chelsea).squad
  proc add(player: PlayerId; bids: seq[Bid]; stage = clubDecides) =
    memory.writeDeal(memory.readDeals.len, Deal(player: player, stage: stage, bids: bids))
  proc bid(club: ClubId; exchanged: varargs[PlayerId]): Bid =
    result = openBid(club, listed, today)
    for player in exchanged: result.exchanges.add Exchange(player: player, worth: 1_000_000)
  add(squad[0].get, @[bid(arsenal)])
  add(squad[4].get, @[bid(brentford), bid(arsenal)], playerDecides)
  add(squad[8].get, @[bid(brentford)], playerDecides)
  add(memory.readClub(arsenal).squad[0].get, @[bid(chelsea, squad[12].get)])
  add(memory.readClub(brentford).squad[0].get, @[bid(chelsea, squad[16].get)])
  add(squad[20].get, sequtils.repeat(bid(brentford), mostBids))

proc close(memory: OriginalMemory; team: ClubId) =
  ## Let nobody change clubs in the country of a team any more.
  let nation = memory.readClub(team).nation.get
  var country = memory.readClub(nation)
  country.bidInterval = 0
  memory.writeClub(nation, country)

proc fillShortlist(memory: OriginalMemory; count: int) =
  ## Put players that nobody approaches here on Arsenal's shortlist.
  var club = memory.readClub(arsenal)
  for i in 0 ..< count: club.shortlist[i].player = memory.readClub(ClubId(700)).squad[i]
  memory.writeClub(arsenal, club)

proc useLoans(memory: OriginalMemory) =
  ## Let Arsenal have had as many players on loan this season as it may.
  const (clubSize, loansAt) = (0x5BA, 0x124)
  memory.write(clubsAt + uint32(int(arsenal) * clubSize + loansAt), 5'u8)

proc prepareChelsea(turn: int): proc (memory: OriginalMemory) =
  ## Everything that can be in the way of a transfer.
  result = proc (memory: OriginalMemory) =
    varyPlayers(chelsea, turn)(memory)
    memory.shrink(arsenal, 20)
    case turn mod 6
    of 0, 1: memory.addBusiness
    of 2: memory.close(chelsea)
    of 3: memory.useLoans
    of 4: memory.fillShortlist(shortlistSize)
    else: memory.appoint(chelsea, 1)

proc approachAll(dealing: Dealing; club: ClubId; turn: int; step = 1) =
  ## Approach the players of a club, or some of them.
  let (squad, talks) = (dealing.listSquad(club), dealing.deals.len)
  for i in countup(turn mod step, squad.high, step):
    let where = "walk " & $(i + 100 * turn)
    dealing.approach(squad[i], arsenal, where, walkOn(where, i + 100 * turn,
                     first = if i mod 3 == 2: loanControl else: buyControl))
    dealing.forgetDeals(left = talks)
  dealing.finish("turn " & $turn)

suite "a bid for a player of another club in a world":
  comparedTest "is made as in the original":
    for turn, club in [brentford, barcelona]: newDealing().approachAll(club, turn, step = 4)

  for turn in 0 .. 5:
    comparedTest "meets all kinds of trouble, " & $turn:
      newDealing(prepareChelsea(turn)).approachAll(chelsea, turn, step = 2)

  comparedTest "is for a player of the reserves":
    const count = 6
    let dealing = newDealing(proc (memory: OriginalMemory) = memory.fillReserves(count))
    for i, id in dealing.listSquad(barcelonaReserves):
      dealing.approach(id, barcelona, "walk " & $i, walkOn("walk " & $i, i))
    dealing.finish("the reserves")

  comparedTest "is for a player of a team of which little is known":
    const (count, shortlistControl) = (4, 5)
    let dealing = newDealing()
    let strangers = toSeq(dealing.game.players.ids).filterIt(
      dealing.game.players[it].club == dealing.game.minorTeam)
    for i, id in strangers[0 ..< count]:
      dealing.approach(id, arsenal, "walk " & $i, walkOn("walk " & $i, i,
                       first = if i mod 2 == 0: buyControl else: shortlistControl))
    dealing.finish("strangers")

  comparedTest "has no more money in it than there is a limit for":
    let dealing = newDealing(proc (memory: OriginalMemory) =
      memory.addBusiness
      var deal = memory.readDeals[0]
      deal.bids[0].value = 49_900_000
      memory.writeDeal(0, deal))
    dealing.approach(dealing.deals[0].player, arsenal, "much money", proc (pages: Pair) =
      for i, control in [adjustControl, moreControl, moreControl, moreControl, doneControl,
                         doneControl]:
        pages.press(control, "click " & $i))
    dealing.finish("much money")

proc cancelChange(kept: set[Bug]): bool =
  ## Offer more for a player, but cancel it. Returns whether the bid has changed.
  let world = readWorld(proc (memory: OriginalMemory) =
    memory.shrink(arsenal, 20)
    memory.addBusiness)
  let deal = world.deals[0]
  let display = newReader([adjustControl, moreControl, doneControl, doneControl])
  display.decideAboutOther(newPeople(world, display, kept).newTrade, deal.player,
                           arsenal)
  world.deals[0] != deal

suite "a bid that is changed":
  test "stays the same when the change is cancelled":
    check not cancelChange({}) # the original kept the change
    check cancelChange({keptCancelledOffers})

# --- Answers ---
# What clubs and people say to bids for their players, in a world and in the original.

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
      for (action, answer) in [(CallUpAction.takeOffShortlist, yesTarget),
                               (CallUpAction.addToShortlist, doneTarget)]:
        pages.press(factfile, $action & ", the player")
        pages.press(ord(PlayerAction.callUp), $action & ", what can be done")
        for number in [ord(action), answer]: pages.press(number, $action)
        while pages.ours.controlNumbers.sorted != @[factfile, doneTarget]:
          pages.press(doneTarget, $action & ", back")
      pages.press(doneTarget, "read"))
    dealing.finish("the country")

# --- Own players ---
# What people decide about their own players in a world and in the original.

const
  poorTeams = [ClubId(607), ClubId(636)] ## Brentford and Doncaster
  (noControl, yesControl) = (0, 1)

proc decide(dealing: Dealing; id: PlayerId; option: OwnPlayerOption; saysYes: bool) =
  ## Choose something for a player if it is offered, answer the question and leave.
  let where = "player " & $id & ", " & $option
  dealing.decideAboutOwn(id, where, proc (pages: Pair) =
    if pages.ours.has(ord(option)): pages.press(ord(option), where)
    while pages.ours.answer[].isNone:
      let isAsked = not pages.ours.has(doneControl)
      pages.press((if not isAsked: doneControl elif saysYes: yesControl else: noControl), where))

proc choosePrice(dealing: Dealing; id: PlayerId) =
  ## Every button for the asking price.
  let where = "price of " & $id
  dealing.decideAboutOwn(id, where, proc (pages: Pair) =
    let endings = if pages.ours.has(ord(setAskingPrice)): @[4, 5, doneControl] else: @[]
    for ending in endings:
      pages.press(ord(setAskingPrice), where)
      for button in [1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 3, 1]:
        pages.press(button, where & ", button " & $button)
      pages.press(ending, where & ", ending " & $ending)
      if ending != doneControl: pages.press(doneControl, where & ", told")
    require pages.press(doneControl, where & ", done").isSome)

proc offerContract(dealing: Dealing; id: PlayerId) =
  ## Every button for a contract.
  let where = "contract of " & $id
  dealing.decideAboutOwn(id, where, proc (pages: Pair) =
    for ending in [50, doneControl]:
      pages.press(ord(offerContract), where)
      for button in [10, 10, 10, 11, 11, 12, 11, 13, 13, 13, 14, 14, 15, 14, 40, 0, doneControl]:
        pages.press(button, where & ", button " & $button)
      for (part, first) in [(41, 20), (42, 30)]:
        pages.press(part, where & ", part " & $part)
        for item in first .. first + 4:
          if pages.ours.has(item):
            pages.press(item, where & ", item " & $item)
            if item != 34: pages.press(doneControl, where & ", item read")
      pages.press(40, where & ", back")
      pages.press(ending, where & ", ending " & $ending)
      if ending == 50: pages.press(doneControl, where & ", told")
    require pages.press(doneControl, where & ", done").isSome)

proc varyPlayers(team: ClubId): proc (memory: OriginalMemory) =
  ## Give the players of a team every state that matters on these pages.
  result = proc (memory: OriginalMemory) =
    let club = memory.readClub(team)
    for i in 0 ..< club.squadSize:
      let id = club.squad[i].get
      var player = memory.readPlayer(id)
      const states = [TransferStatus.undecided, forSale, wantsToGo, forLoan, keptByClub]
      player.transferStatus = states[i mod states.len]
      player.settled = 4 * i
      player.isContractOver = i mod 7 == 2
      player.hasWorkPermit = i mod 11 != 3
      if i mod 4 == 1: player.offer = some(player.contract)
      if i mod 6 in 4 .. 5:
        player.isOnLoan = true
        player.loanClub = some(chelsea)
        player.loanUse = unused.after(i mod 4)
      if i mod 3 == 1: player.askingPrice = 1_250_000
      memory.writePlayer(id, player)

proc compareDecisions(team: ClubId; turn: int) =
  ## Something else for every player, and what follows from it.
  let dealing = newDealing(varyPlayers(team))
  for i, id in dealing.listSquad(team):
    let options = listOwnOptions(dealing.game, id, true, allBugs)
    dealing.decide(id, options[(i + turn) mod options.len], saysYes = i mod 9 != 8)
  dealing.finish("turn " & $turn)

suite "a player of one's own in a world":
  comparedTest "has the original's asking price and contract":
    let dealing = newDealing()
    for i, id in dealing.listSquad(arsenal):
      if i mod 5 == 0: dealing.choosePrice(id)
      if i mod 5 == 1: dealing.offerContract(id)
    for team in poorTeams: dealing.offerContract(dealing.listSquad(team)[0])
    dealing.finish("prices and contracts")

  for turn in 0 .. 5:
    comparedTest "goes where the original lets him go, " & $turn:
      compareDecisions(if turn mod 2 == 0: arsenal else: barcelona, turn)
