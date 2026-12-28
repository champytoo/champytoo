## Bids for players of other clubs, in a world and in the original.

import std/[options, sequtils]
import dealings, known_runs, pairs, reader_display, suites, walks, world_days
import host/[live_deals, live_game]
import offices/[own_people, other_player, transfer_office]
import original_saves/[addresses, original_memory]
import sim/deals
from player import doneControl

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
  const (clubsAt, clubSize, loansAt) = (0x585260'u32.listed, 0x5BA, 0x124)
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

proc cancelChange(mistakes: set[YearMistake]): bool =
  ## Offer more for a player, but cancel it. Returns whether the bid has changed.
  let world = readWorld(proc (memory: OriginalMemory) =
    memory.shrink(arsenal, 20)
    memory.addBusiness)
  let deal = world.deals[0]
  let display = newReader([adjustControl, moreControl, doneControl, doneControl])
  display.decideAboutOther(newPeople(world, display, mistakes).newTransferOffice, deal.player,
                           arsenal)
  world.deals[0] != deal

suite "a bid that is changed":
  test "stays the same when the change is cancelled":
    check not cancelChange({}) # the original kept the change
    check cancelChange({keptCancelledOffers})
