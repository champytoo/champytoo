## What the original gets wrong about contracts and the prices of players, and the port does not.
## There is no original behind these games.
##
## Needs nothing of the original.

import std/options
import io/official_files
import play/doors
import play/competitions/[competitions_today, league_ends, organizer, playoffs]
import play/days/[everybody, football_year]
import play/transfers/[own_player, trade]
import sim/[contracts, own_players, playoffs, wages]
import ui/[asking_price, bars, game_fonts]
import world/[creation, worlds]
import invented_files, quiet_display, reader_display, suites

const
  someone = PlayerId(0)
  buyer = ClubId(592)
  leavers = {nonPromotionRelease}
  largeLoss = 60 * 100_000.0 ## that costs so much trust that 16 bits have no room for it

proc newWorld(country: Country): World =
  create(NewWorld(leagues: {country}, random: Random(state: 1997),
                  readOfficial: openOfficial(inventedFolder)))

template player(world: World): untyped = world.game.players[someone]

proc newSeason(country: Country; kept: set[Bug]): Organizer =
  ## The first day of a season. All players may leave if their club is not promoted.
  let (world, doors) = (newWorld(country), newDoors())
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    discard
  let display = newQuietDisplay(readGameFonts().measure)
  result = world.newOrganizer(display, doors, kept)
  result.playToday(display)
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
  result.holdPlayoffs(newQuietDisplay(readGameFonts().measure), plan)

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

suite "contracts and prices":
  test "let players leave when their club loses the playoffs, but not when it wins them":
    let (now, before) = (endPlayoffs({}), endPlayoffs({forgottenClauses}))
    let first = now.tableOf(now.world.game.famous[englishFirst]).goUp
    for organizer in [now, before]: check not organizer.mayLeave(englishFirst, first)
    check now.mayLeave(englishFirst, first + 1)
    check not before.mayLeave(englishFirst, first + 1)

  test "let players leave when their club is not promoted in Spain":
    for kept in [set[Bug]({}), {forgottenClauses}]:
      let organizer = newSeason(spain, kept)
      organizer.finishSpain(newQuietDisplay(readGameFonts().measure))
      let table = organizer.tableOf(organizer.world.game.famous[spanishSecond])
      for i, line in table.lines:
        if organizer.world.game.clubs[line.club].isReserveTeam: continue
        check organizer.mayLeave(spanishSecond, i) == (kept == {} and line.fate != goesUp)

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
