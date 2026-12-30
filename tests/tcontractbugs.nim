## What the original gets wrong about contracts, wages and the prices of players, and the port does
## not.
##
## Needs nothing of the original.

import std/[math, options, sequtils]
import helpers/[displays, invented_worlds, suites]
import play/doors
import play/competitions/[competitions_today, league_days, organizer, playoffs]
import play/days/[everybody, football_year, season_end]
import play/transfers/[own_player, trade]
import sim/[games, players]
import sim/competitions/group_stages
import sim/players/reports
import sim/transfers/[contracts, joining, market, player_choices, wages, worth]
import ui/[bids, lettering, page_parts]
import world/[bookkeeping, creation, worlds]

# --- Contracts ---
# What the original gets wrong about contracts and the prices of players, and the port does not.
# There is no original behind these games.

const
  someone = PlayerId(0)
  buyer = ClubId(592)
  veteran = "Oldman"
  leavers = {nonPromotionRelease}
  largeLoss = 60 * 100_000.0 ## that costs so much trust that 16 bits have no room for it

proc newWorld(country: Country): World =
  newInventedWorld({country})

template player(world: World): untyped = world.game.players[someone]

proc newSeason(country: Country; kept: set[Bug]): Organizer =
  ## The first day of a season. All players may leave if their club is not promoted.
  let (world, doors) = (newWorld(country), newDoors())
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    discard
  let display = newQuietDisplay(readGameFonts().measure)
  result = world.newOrganizer(display, doors, kept)
  result.playToday
  for player in world.game.players.items.mitems:
    (player.clauses, player.isContractOver) = (leavers, false)

proc mayLeave(organizer: Organizer; division: FamousCompetition; line: int): bool =
  ## May the players of a club leave now because it has not been promoted?
  let club = organizer.tableOf(organizer.world.game.famous[division]).lines[line].club
  let member = organizer.world.game.clubs[club].squad[0].get
  nonPromotionRelease in organizer.world.game.players[member].dueClauses

proc endPlayoffs(kept: set[Bug]): Organizer =
  ## Let the first of the four of England's First Division that play for promotion win.
  result = newSeason(england, kept)
  let (plan, game) = (englishPlayoffPlan, result.world.game)
  let (cup, division) = (game.famous[plan.cup], game.famous[englishFirst])
  template table: untyped = result.tableOf(division)
  for line in table.goUp ..< table.goUp + table.playToGoUp: table.lines[line].fate = inPlayoffs
  result.beginKnockout(cup, plan.finalRound, @[table.lines[table.goUp].club,
                                                table.lines[^1].club])
  result.world.game.competitions[cup].lastMatch = game.today
  result.world.game.today = some(game.today.get.dayAfter)
  result.holdPlayoffs(plan)

proc isReleased(age: int; kept: set[Bug]): bool =
  ## May somebody go to a much bigger club, so many days after he has signed his contract?
  let world = newWorld(england)
  let club = world.player.club.get
  for (id, reputation) in [(club, 1), (buyer, 20)]:
    (world.game.clubs[id].reputation, world.game.clubs[id].squadQuality) = (reputation,
                                                                            reputation * 10)
  world.player.clauses = {bigClubRelease}
  world.player.joined = some(world.game.today.get.daysLater(-age))
  world.player.isContractOver = false
  openMarket(world.game, nil, kept).isReleasedFor(world.player, buyer)

proc limitWages(world: World; kept: set[Bug]): seq[float] =
  ## The most that clubs would pay their own players, whose contracts could soon end for nothing.
  result = @[]
  var market = openMarket(world.game, nil, kept)
  var random = Random(state: 1)
  for id, player in market.game.players.items.mpairs:
    if player.club.isNone or not market[player.club.get].isReal: continue
    (player.wage, player.clauses) = (1.0, {freeOnExpiry})
    market.game.clubs[player.club.get].wageLimit = 0
    result.add market.limitWage(PlayerId(id), player.club.get, random)

proc choosePrice(world: World; kept: set[Bug]; target: int) =
  ## Let a person click something on the page for the price of a player.
  let display = newReader([ord(setAskingPrice), target, doneTarget, doneTarget])
  display.decideAboutPlayer(newPeople(world, display, kept).newTrade, someone)

proc beginJune(kept: set[Bug]): tuple[recent, past: seq[(int, int)]] =
  ## The years and months of the transfers of the last twelve months, and of the older ones, when
  ## June begins. The last one is of June too.
  let world = newInventedWorld({england})
  world.transfers = @[]
  for (year, month) in [(1998, 6), (1999, 5), (1998, 7), (1998, 6)]:
    world.transfers.add Transfer(date: Date(year: year, month: month, day: 1))
  world.beginMonth(Date(year: 1999, month: 6, day: 1), kept)
  result.recent = world.transfers.mapIt((it.date.year, it.date.month))
  for it in world.pastTransfers: result.past.add (it.transfer.date.year, it.transfer.date.month)

proc bidForVeteran(kept: set[Bug]): tuple[bids: int; isTold: bool] =
  ## A person bids for somebody who stops at the end of the season, and offers him for another
  ## player too. How many of the two bids are left then, and does the person hear of it?
  let world = newWorld(england)
  let club = world.clubsOf(englishPremier).filterIt(some(it) != world.player.club)[0]
  world.letJoin(club)
  world.player.endsCareer = true
  (world.player.ability, world.player.secondName) = (1, veteran)
  let bid = Bid(club: club, kind: unlisted, value: 1e6)
  var swap = bid
  swap.exchanges = @[Exchange(player: someone)]
  world.deals = @[Deal(player: someone, bids: @[bid]), Deal(player: PlayerId(1), bids: @[swap])]
  let display = newQuickWatcher()
  newPeople(world, display, kept).endSeason
  (world.deals.mapIt(it.bids.len).sum, display.hasRead(veteran))

proc keepsOnShortlist(kept: set[Bug]): tuple[plays, isTold: bool] =
  ## Does somebody who should stop play on because a person has him on the shortlist? If not, does
  ## the person hear of it?
  let world = newWorld(england)
  let club = world.clubsOf(englishPremier).filterIt(some(it) != world.player.club)[0]
  world.letJoin(club)
  world.player.endsCareer = true
  (world.player.ability, world.player.secondName) = (1, veteran)
  world.game.putOnShortlist(club, 0, ShortlistPlace(player: some(someone)), world.random)
  let display = newQuickWatcher()
  newPeople(world, display, kept).endSeason
  (world.player.secondName == veteran, display.hasRead(veteran))

proc bidOfBigClub(kept: set[Bug]): TransferKind =
  ## A much bigger club wants somebody whom his own one would only lend, but whose contract lets him
  ## go there. What does it ask for?
  let world = newWorld(england)
  let club = world.player.club.get
  for (id, reputation) in [(club, 1), (buyer, 20)]:
    (world.game.clubs[id].reputation, world.game.clubs[id].squadQuality) = (reputation,
                                                                            reputation * 10)
  (world.game.clubs[buyer].cash, world.player.clauses) = (1e8, {bigClubRelease})
  world.player.joined = some(world.game.today.get.daysLater(-1000))
  (world.player.isContractOver, world.player.transferStatus) = (false, forLoan)
  world.deals.setLen(0)
  let people = newPeople(world, newQuietDisplay(readGameFonts().measure), kept)
  people.onNewMarket:
    discard people.market.makeBid(buyer, ShortlistPlace(player: some(someone)),
      proc (market: var Market; place: BidPlace; random: var Random) = discard, people.random)
    result = people.market.deals[0].bids[0].kind

proc canRecall(isLate: bool; kept: set[Bug]): bool =
  ## May a club call back somebody whom it has lent out, before the transfer deadline or after it?
  let world = newWorld(england)
  let country = world.game.clubs[world.player.club.get].nation.get
  world.game.clubs[country].bidInterval = if isLate: 0 else: 1
  (world.player.isOnLoan, world.player.loanClub) = (true, some(buyer))
  recallFromLoan in world.game.listOwnOptions(someone, reservesHaveRoom = false, kept)

suite "contracts and prices":
  test "keep all transfers, also those that are more than a year old":
    check beginJune({}) == (@[(1999, 5), (1998, 7)], @[(1998, 6), (1998, 6)])
    check beginJune({lostTransfers}) == (@[(1998, 6), (1999, 5)], @[])

  test "end the talks about a player who retires, and tell who wanted him":
    check bidForVeteran({}) == (0, true)
    check bidForVeteran({inheritedBids}) == (2, false)

  test "do not go on for ever because a person has a player on the shortlist":
    check keepsOnShortlist({}) == (false, true)
    check keepsOnShortlist({endlessCareers}) == (true, false)

  test "let a big club buy whom his contract lets go there, also if he is listed for loan":
    check bidOfBigClub({}) == unlisted
    check bidOfBigClub({loanBlocksClause}) == onLoan

  test "let players leave when their club loses the playoffs, but not when it wins them":
    let (now, before) = (endPlayoffs({}), endPlayoffs({forgottenClauses}))
    let first = now.tableOf(now.world.game.famous[englishFirst]).goUp
    for organizer in [now, before]: check not organizer.mayLeave(englishFirst, first)
    check now.mayLeave(englishFirst, first + 1)
    check not before.mayLeave(englishFirst, first + 1)

  test "let players leave when their club is not promoted in Spain":
    for kept in [set[Bug]({}), {forgottenClauses}]:
      let organizer = newSeason(spain, kept)
      organizer.finishSpain
      let table = organizer.tableOf(organizer.world.game.famous[spanishSecond])
      for i, line in table.lines:
        if organizer.world.game.clubs[line.club].isReserveTeam: continue
        check organizer.mayLeave(spanishSecond, i) == (kept == {} and line.fate != goesUp)

  test "let a club call back whom it has lent out, also after the transfer deadline":
    check canRecall(isLate = false, {}) and canRecall(isLate = true, {})
    check canRecall(isLate = false, {noLateRecall}) and not canRecall(isLate = true, {noLateRecall})

  test "let nobody go to a big club in the first year of a contract":
    check not isReleased(age = 364, {})
    check isReleased(age = 366, {})
    check isReleased(age = 364, {earlyRelease})

  test "keep players who are worth more than their wages until the end of a contract":
    # The later in the month it is, the fewer weeks are left that a club has to pay for.
    let world = newWorld(england)
    world.game.today = some(Date(year: 1997, month: 7, day: 31))
    world.game.weekday = world.game.today.get.weekday
    let (now, before) = (world.limitWages({}), world.limitWages({wrongDayOfOffer}))
    var more = 0
    for i, limit in now:
      check limit >= before[i]
      if limit > before[i]: inc more
    check more > 0

  test "cost a board all its trust after a very large loss":
    check countLostConfidence(largeLoss, limit = 100_000, overflows = false) > mostConfidence
    check countLostConfidence(largeLoss, limit = 100_000, overflows = true) < mostConfidence

  test "let a price follow what the player is worth again":
    for kept in [set[Bug]({}), {stuckPrice}]:
      let world = newWorld(england)
      world.choosePrice(kept, setPriceTarget)
      check world.player.isPriceFixed
      world.choosePrice(kept, automaticTarget)
      check world.player.isPriceFixed == (kept != {})

  test "let a new club begin with a price of its own":
    for kept in [set[Bug]({}), {stuckPrice}]:
      let world = newSeason(england, kept).world
      world.choosePrice(kept, setPriceTarget)
      let people = newPeople(world, newQuietDisplay(readGameFonts().measure), kept)
      let move = Move(player: someone, newClub: buyer, kind: listed,
                      contract: world.player.contract)
      people.onNewMarket: people.market.transfer(move, people.books, people.random)
      check world.player.club == some(buyer)
      check world.player.isPriceFixed == (kept != {})

  test "know a price for whoever is made up for a match between countries":
    # The squad of the country can be looked at after the match, and shows it.
    let world = newWorld(england)
    let country = world.player.nation.get
    world.game.players[someone].club = some(country)
    world.game.players[someone].isMadeUp = true
    var random = Random(state: 1)
    let market = openMarket(world.game, nil)
    check market.countryOfPlay(world.player) == country
    check market.estimateWorth(someone, untroubled, none(ClubId), random) > 0

# --- Silent anger ---
# Somebody who plays regularly and finds his price too high keeps quiet, and gets unhappier. In the
# original that happens whenever anybody asks what he thinks, and here once a day.

const (excessivePrice, playsAlways, inGoodMood) = (5e7, 100, 15)

proc newAngryWorld(): World =
  ## All players play regularly at clubs that suit them, and cost far too much.
  result = newWorld(england)
  let today = result.game.today.get
  for player in result.game.players.items.mitems:
    (player.isPriceFixed, player.askingPrice) = (true, excessivePrice)
    (player.settled, player.morale, player.level) = (playsAlways, inGoodMood, 1)
    (player.isContractOver, player.transferStatus) = (false, TransferStatus.undecided)
    player.joined = some(today.daysLater(-3 * 365))

proc listAngry(world: World; kept: set[Bug]): seq[PlayerId] =
  ## Who keeps quiet about his price. Everybody is asked twice.
  result = @[]
  var market = openMarket(world.game, nil, kept)
  var random = Random(state: 1)
  for id, player in world.game.players:
    if player.club.isNone or not market[player.club.get].isReal: continue
    let isAngry = market.findGrief(id, random) == some(dislikesPrice)
    check market.findGrief(id, random).isSome == isAngry
    if isAngry and market.findComplaint(id, random).isNone: result.add id
  world.game = market.game
  check (random == Random(state: 1)) == (kept == {})

suite "players who keep quiet about their price":
  test "do not mind being asked":
    let world = newAngryWorld()
    let angry = world.listAngry({})
    check angry.len > 100
    check angry.allIt(world.game.players[it].morale == inGoodMood)
    let before = newAngryWorld()
    check before.listAngry({changedByLooking}).anyIt(before.game.players[it].morale < inGoodMood)

  test "get unhappier once a day":
    let world = newAngryWorld()
    let angry = world.listAngry({})
    var market = openMarket(world.game, nil)
    var random = Random(state: 1)
    for id in angry: discard market.passWishDay(id, random)
    let moods = angry.mapIt(market.game.players[it].morale)
    check moods.sum < angry.len * inGoodMood # though some managers can even cheer them up
    check moods.countIt(it != inGoodMood) > angry.len div 4

# --- Demands ---
# What the original gets wrong about what players ask for, and the port does not. There is no
# original behind this game.

const nobody = Player(reputation: -1, level: 20, potential: 60, settled: 0)

proc openMarketOf(world: World; kept: set[Bug] = {}): Market =
  openMarket(world.game, nil, kept)

suite "bugs of what players ask for":
  let world = newInventedWorld()
  let buyer = world.clubsOf(englishPremier)[0]
  template player: untyped = world.game.players[PlayerId(0)]
  proc join(member: Player; age: int) =
    ## Put a player without a club into the game.
    player = member
    player.club = world.game.freeTransfer
    player.born = Date(year: world.game.today.get.year - age, month: 1, day: 1)

  test "are fixed: a nobody does not ask for the wage of a star":
    join(nobody, age = 28)
    let wage = world.openMarketOf().demandWage(PlayerId(0), buyer)
    let starWage = world.openMarketOf({overflowingDemands}).demandWage(PlayerId(0), buyer)
    player.reputation = 0
    check wage == world.openMarketOf({overflowingDemands}).demandWage(PlayerId(0), buyer)
    check starWage > 10 * wage

  test "are fixed: whoever can only get worse does not ask for a long contract":
    join(Player(level: 150, potential: 10), age = 17)
    let fixed = world.openMarketOf()
    let kept = world.openMarketOf({overflowingDemands})
    check fixed.countYears(player, forLong, extraYears = 3) == 1
    check kept.countYears(player, forLong, extraYears = 3) > 1

# --- How good players seem ---
# How good players seem to the port where the original gets it wrong. `tquestions.nim` compares
# the rest with the original's answers.

func rateAt(age: int; keeps = false; isGoalkeeper = false): int =
  ## How good somebody seems who is only different by his age.
  let game = Game(today: some(Date(day: 1, month: 6, year: 1998)), season: 1997, usualRating: 690)
  var player = Player(reputation: 100, potential: 100,
                      born: Date(day: 1, month: 1, year: 1998 - age))
  for skill in player.attributes.mitems: skill = 13 # so that he is well within both limits
  player.positions[if isGoalkeeper: goalkeeper else: midfielder] = 2
  game.seemingLevel(player, if keeps: {noPrime} else: {})

suite "how good players seem in the port alone":
  test "gets less in the best years, and not all at once":
    for (isGoalkeeper, first, last) in [(false, 26, 31), (true, 28, 32)]:
      for age in first ..< last:
        check rateAt(age, isGoalkeeper = isGoalkeeper) >
          rateAt(age + 1, isGoalkeeper = isGoalkeeper)
    check rateAt(27) > rateAt(27, keeps = true)

  test "forgets the best years if it is to":
    check rateAt(27, keeps = true) == rateAt(29, keeps = true)

  test "counts stamina and pace, and what a midfielder needs":
    let game = Game(today: some(Date(day: 1, month: 6, year: 1998)), season: 1997, usualRating: 690)
    proc rate(position: Position; strong: set[Attribute]; misjudged: set[Misjudgement]): int =
      var player = Player(reputation: 100, potential: 100, born: Date(day: 1, month: 1, year: 1970))
      for attribute, skill in player.attributes.mpairs:
        skill = if attribute in strong: 20 else: 10
      player.positions[position] = 2
      game.seemingLevel(player, misjudged)
    for (position, attributes) in [
        (midfielder, {stamina, pace, passing, tackling, creativity, positioning}),
        (defender, {stamina, pace}), (attacker, {stamina, pace})]:
      for attribute in attributes:
        check rate(position, {attribute}, {}) > rate(position, {}, {})
        check rate(position, {attribute}, {skippedSkills}) == rate(position, {}, {skippedSkills})
