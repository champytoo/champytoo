## The daily search of the computer's clubs for players, against the original's.

import std/[os, sequtils]
import host/[computer, layout, live_game, market_bridge, original, processor]
import original_saves/[deal_reader, original_memory, random_reader]
import sim/[named_values, random, teams]
import sim/transfers/[bids, hindrances, market]
import known_runs, leftovers, match_days, pairs, player, states, suites

const
  goOnWithTalksAt = 0x7C590'u32
  (answerBidAt, hindranceAt, boardsAt) = (0x88884'u32, 0x7FFD0'u32, 0x80930'u32)
  (playerStep, clubStep, nobody) = (2, 89, -1)
  (weekdayAt, daysPlayedAt) = (0xA44970'u32.listed, 0xA3AF7A'u32.listed)
  (monday, workingDays, days) = (2, 5, 8)
  marketParts = [(0xF6ED8'u32, 4), (0xA3AF24'u32, 2), (0xA08168'u32, 200 * 0x341),
                 (0x585260'u32, 1500 * 0x5BA), (0x1F3DE0'u32, 8000 * 0x168)]
  months = ["1997-08", "1998-01", "1998-06"] ## as recorded by `season`
  busiestMonths = ["1997-08", "1998-02", "1998-06"]
  (acceptControl, considerControl, refuseControl) = (3, 4, 5)
  fewestDecisions = 4
  rulesMonth = "1998-02"
  wishes = 5 ## that a club looks at

proc readMarket(memory: OriginalMemory): string =
  ## The clubs, players and deals, and the random numbers.
  memory.clearUnusedDeals
  memory.clearUnusedFlags
  result = ""
  for (start, size) in marketParts: result.add memory.readBytes(start.listed, size)

proc shopForDays(path: string) =
  ## Let the clubs look for players on some days in both, and let the talks go on in between. Those
  ## tell of the biggest transfers, even if nobody plays.
  var pair = newPair(path, nil)
  pair.ignoresAnswers = true
  for day in 1 .. days:
    for player in pair.players:
      let memory = player.computer.memory
      memory.write(weekdayAt, uint8(monday + day mod workingDays))
      memory.write(daysPlayedAt, memory.read(daysPlayedAt, int16) + 1)
    for (routine, what) in [(goShoppingAt, "the market on day "),
                            (goOnWithTalksAt, "talks on day ")]:
      var answer = pair.begin(routine, noRegisters, what & $day)
      while answer.isNone:
        answer = pair.press(pair.original.controls[^1].number, "a page of " & what & $day)
      let market = pair.port.computer.memory.readMarket
      note(market)
      if pair.original.computer.memory.readMarket != market:
        raise newException(Mismatch, what & $day)
  pair.compareEverything(timesOfDay)

proc shopAlone(computer: Computer): seq[Note] =
  ## The same without the talks, so that the bids become more and more.
  let memory = computer.memory
  result = @[]
  for day in 1 .. days:
    memory.write(weekdayAt, uint8(monday + day mod workingDays))
    memory.write(daysPlayedAt, memory.read(daysPlayedAt, int16) + 1)
    computer.call(goShoppingAt, noRegisters)
    result.add Note(what: "the market on day " & $day, result: memory.readMarket)

proc planAll(computer: Computer): seq[Note] =
  ## Let all clubs think before a season about whom to sell and to buy.
  computer.call(planAllSquadsAt, noRegisters)
  # The port names only one busy club in twenty, so that another one is shown last.
  computer.memory.clearPage
  @[Note(what: "all plans", result: computer.memory.readMarket)]

proc complicate(memory: OriginalMemory; id: PlayerId; random: var Random) =
  ## Change what decides about a player, in one of many ways.
  var player = memory.readPlayer(id)
  case random.below(14)
  of 0, 1: player.isContractOver = true
  of 2: player.clauses.incl bigClubRelease
  of 3: player.refusedOffer = float(1000 * random.below(500))
  of 4: player.transferStatus = forLoan
  of 5: player.transferStatus = released
  of 6: player.daysInjured = random.below(30)
  of 7: player.reputation = random.below(200)
  of 8: player.isOnLoan = true
  of 9, 10: player.askingPrice = 0 # so that the clubs do not agree on what he is worth
  else: player.transferStatus = random.pick(undecided .. wantsToGo)
  memory.writePlayer(id, player)

proc complicate(memory: OriginalMemory) =
  ## Make rare cases frequent: clubs that could exchange players, contracts that are over, clubs
  ## with few or many players and other deadlines.
  var random = Random(state: 1)
  let clubs = memory.count(clubTable)
  for number in 0 ..< clubs:
    let id = ClubId(number)
    var club = memory.readClub(id)
    if club.isNational or club.squadSize == 0: continue
    for i in 0 ..< wishes:
      let wish = club.shortlist[i].player
      if wish.isNone: continue
      memory.complicate(wish.get, random)
      let owner = memory.readPlayer(wish.get).club.get
      var other = memory.readClub(owner)
      other.shortlist[^(1 + random.below(8))] = ShortlistPlace(
        player: club.squad[random.below(club.squadSize)],
        insteadOf: other.squad[random.below(max(1, other.squadSize))], importance: 1)
      memory.writeClub(owner, other)
    club = memory.readClub(id)
    club.borrowedThisSeason = random.below(7)
    club.borrowed = random.below(4)
    memory.writeClub(id, club)

proc involveHuman(memory: OriginalMemory) =
  ## Let clubs want players of the person's club, and the person want players that clubs want.
  let game = memory.readGame
  var own: ClubId
  for id in game.clubs.ids:
    if game.isLedByHuman(id): own = id
  var (wanted, wishes) = (0, 0)
  var team = memory.readClub(own)
  for id in game.clubs.ids:
    if game.isNational(id):
      var country = memory.readClub(id)
      country.bidInterval = 1 # on the first day nobody has looked at the calendar yet
      memory.writeClub(id, country)
    if not game.isPlayed(id) or game.isNational(id) or id == own: continue
    var club = memory.readClub(id)
    if club.personality mod 2 == 0 and wanted < team.squadSize:
      club.shortlist[0] = ShortlistPlace(player: team.squad[wanted], importance: 1)
      memory.writeClub(id, club)
      var player = memory.readPlayer(team.squad[wanted].get)
      player.transferStatus = undecided.after(wanted mod 4)
      memory.writePlayer(team.squad[wanted].get, player)
      inc wanted
    elif club.shortlist[0].player.isSome and wishes < shortlistSize:
      team.shortlist[wishes].player = club.shortlist[0].player
      inc wishes
  memory.writeClub(own, team)
  memory.write(weekdayAt, uint8(monday))

proc answerAll() =
  ## Go through the pages that a person sees on such a day.
  var pair = newPair(mainMenu, involveHuman)
  pair.ignoresAnswers = true
  var pages, decisions = 0
  var answer = pair.begin(goShoppingAt, noRegisters, "the first page")
  while answer.isNone:
    let numbers = pair.original.controls.mapIt(it.number)
    var choice = numbers[^1] # to go on
    if refuseControl in numbers: # a bid for one of the person's players
      choice = [acceptControl, refuseControl, considerControl][decisions mod 3]
      inc decisions
    inc pages
    answer = pair.press(choice, "page " & $pages)
  if decisions < fewestDecisions: raise newException(Mismatch, $decisions & " decisions")
  # The original turns the pointer while the clubs think.
  for player in pair.players: player.computer.memory.clearPage
  pair.compareEverything(timesOfDay)

proc compareAnswers(computer: Computer) =
  ## Ask the clubs about each bid, at each moment, with and without the original.
  let memory = computer.memory
  for number, deal in memory.readDeals:
    for place in 0 ..< deal.bids.len:
      for moment in BidMoment:
        var market = computer.openLiveMarket.market
        var random = memory.readRandom
        market.answerBid(BidPlace(deal: number, bid: place), moment, random)
        computer.call(answerBidAt, {eax: number, edx: place, ebx: ord(moment)})
        let where = "deal " & $number & ", bid " & $place & ", " & $moment
        if market.deals[number] != memory.readDeals[number]:
          raise newException(Mismatch, where & ": another answer")
        if market.player(deal.player).refusedOffer != memory.readPlayer(deal.player).refusedOffer:
          raise newException(Mismatch, where & ": the club remembers something else")
        if random != memory.readRandom:
          raise newException(Mismatch, where & ": other random draws")
        note($market.deals[number] & $market.player(deal.player).refusedOffer & $random)

func listInvolved(deals: seq[Deal]): seq[tuple[player: PlayerId; replaces: Option[PlayerId]]] =
  ## All players in the talks, and those whose place they are to take.
  result = @[]
  for deal in deals:
    for bid in deal.bids:
      result.add (deal.player, bid.replaces)
      for exchange in bid.exchanges: result.add (exchange.player, exchange.replaces)

proc compareHindrances(computer: Computer) =
  ## Ask what hinders clubs from talks about players in whom somebody is interested, or nobody.
  let market = computer.openLiveMarket.market
  let involved = market.deals.listInvolved
  var clubs: seq[ClubId]
  for id in market.game.clubs.ids:
    if market[id].isPlayed and not market.club(id).isNational: clubs.add id
  for number in countup(0, market.game.players.len - 1, playerStep):
    let club = clubs[number * clubStep mod clubs.len]
    for (player, replaces) in [involved[number mod involved.len], (PlayerId(number),
                               involved[number div 2 mod involved.len].replaces)]:
      let (seller, isLoan) = (market.player(player).club.get, number mod 2 == 0)
      let found = market.findHindrance(Approach(player: player, buyer: club, replaces: replaces,
                                                isLoan: isLoan))
      let expected = computer.call(hindranceAt, {eax: int(club), edx: int(player),
        ebx: (if replaces.isSome: int(replaces.get) else: nobody), ecx: int(seller)}, ord(isLoan))
      if ord(found) != (expected and 0xFF):
        raise newException(Mismatch, $player & " for " & $club & ": " & $found)
      let price = float(number mod 3 * number)
      let view = market.askBoards(player, club, price)
      let halves = cast[array[2, int32]](price)
      let boards = computer.call(boardsAt, {eax: int(seller), edx: int(club), ebx: int(player)},
                                 int(halves[0]), int(halves[1]), 0, nobody, nobody, int(textPlace))
      if ord(view) != (boards and 0xFF):
        raise newException(Mismatch, $player & " for " & $club & ": " & $view)
      note($found & $view)

proc checkRules(snapshot: string) =
  ## Ask about the talks that have begun after some days. If the port is alone, it takes the place
  ## of the original there too.
  let player = restoreFrom(snapshot, if isAlone(): portToCompare else: originalOnly)
  complicate(player.computer.memory)
  let computer = player.computer
  player.perform(proc () =
    for day in computer.shopAlone: note(day.result)
    computer.compareHindrances
    computer.compareAnswers)
  player.original.close

proc check(snapshot: string; prepare: proc (memory: OriginalMemory);
           work: proc (computer: Computer): seq[Note] {.nimcall, gcsafe.}) =
  let pair = newPair(snapshot, prepare)
  pair.doBoth(work)
  pair.compareEverything(timesOfDay)

suite "the clubs' search for players":
  for month in months:
    comparedTest "goes as in the original in " & month:
      let path = seasonFolder / month
      if fileExists(path): shopForDays(path) else: skip()
  comparedTest "follows the original's rules about talks and bids":
    let path = seasonFolder / rulesMonth
    if fileExists(path): checkRules(path) else: skip()
  comparedTest "asks the person whom it concerns":
    answerAll()
  for month in busiestMonths:
    comparedTest "copes with rare cases as the original does in " & month:
      let path = seasonFolder / month
      if fileExists(path): check(path, complicate, shopAlone) else: skip()
    comparedTest "plans before a season as the original does in " & month:
      let path = seasonFolder / month
      if fileExists(path): check(path, complicate, planAll) else: skip()
