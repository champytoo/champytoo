## What a person does about players of other clubs, on the port's pages and the original's.

import std/[options, sequtils]
import host/[computer, deals_bridge, live_deals, live_game, original, processor]
import original_saves/[addresses, original_memory]
import sim/[bugs, deals, games]
import known_runs, pairs, player, states, suites, walks

const
  buyControl = 0
  loanControl = 1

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

proc approachAll(pair: Pair; club: ClubId; turn: int; step = 1) =
  ## Approach the players of a club, or some of them.
  let squad = toSeq(pair.original.computer.memory.readClub(club).squad).filterIt(it.isSome)
  let talks = pair.original.computer.memory.readDeals.len
  for i in countup(turn mod step, squad.high, step):
    pair.walk(decideAboutOtherAt, {eax: int(squad[i].get), edx: int(arsenal)}, i + 100 * turn,
              first = if i mod 3 == 2: loanControl else: buyControl)
    # Nobody may be in talks about too many players.
    for player in pair.players:
      player.computer.memory.write(0xA3AF24'u32.listed, int16(talks))
  pair.compareEverything

proc cancelChange(keptBugs: set[Bug]): bool =
  ## Offer more for a player, but cancel it. Returns whether the bid has changed.
  const (adjustControl, moreControl) = (3, 4)
  let port = restore(mainMenu, OriginalOptions(takesShortcuts: true, showsOwnPages: true,
                                               keptBugs: keptBugs))
  let computer = port.computer
  computer.memory.shrink(arsenal, 20)
  computer.memory.addBusiness
  let deal = computer.memory.readDeals[0]
  port.perform(proc () =
    computer.call(decideAboutOtherAt, {eax: int(deal.player), edx: int(arsenal)}))
  for control in [adjustControl, moreControl, doneControl]: port.press(control)
  computer.memory.readDeals[0] != deal

suite "a bid for a player of another club":
  for turn in 0 .. 1:
    comparedTest "is made as in the original, " & $turn:
      openMenu().approachAll([brentford, barcelona][turn], turn, step = 4)

  for turn in 0 .. 5:
    comparedTest "meets all kinds of trouble, " & $turn:
      openMenu(prepareChelsea(turn)).approachAll(chelsea, turn, step = 2)

  comparedTest "is for a player of the reserves":
    const count = 6
    let pair = openMenu(proc (memory: OriginalMemory) = memory.fillReserves(count))
    let squad = pair.original.computer.memory.readClub(barcelonaReserves).squad
    for i in 0 ..< count:
      pair.walk(decideAboutOtherAt, {eax: int(squad[i].get), edx: int(barcelona)}, i)
    pair.compareEverything

  comparedTest "is for a player of a team of which little is known":
    const (count, shortlistControl) = (4, 5)
    let pair = openMenu()
    let game = pair.original.computer.memory.readGame
    let strangers = toSeq(game.players.ids).filterIt(game.players[it].club == game.minorTeam)
    for i, id in strangers[0 ..< count]:
      pair.walk(decideAboutOtherAt, {eax: int(id), edx: int(arsenal)}, i,
                first = if i mod 2 == 0: buyControl else: shortlistControl)
    pair.compareEverything

  comparedTest "has no more money in it than there is a limit for":
    const (adjustControl, moreControl) = (3, 4)
    let pair = openMenu(proc (memory: OriginalMemory) =
      memory.addBusiness
      var deal = memory.readDeals[0]
      deal.bids[0].value = 49_900_000
      memory.writeDeal(0, deal))
    let id = pair.original.computer.memory.readDeals[0].player
    pair.begin(decideAboutOtherAt, {eax: int(id), edx: int(arsenal)}, "the page")
    for i, control in [adjustControl, moreControl, moreControl, moreControl]:
      pair.press(control, "click " & $i)
    pair.close

  test "stays the same when a change of it is cancelled":
    check not cancelChange({}) # the original kept the change
    check cancelChange({keptCancelledOffers})
