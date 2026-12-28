## The contracts that players have when a game begins. Of some the database knows since when and
## until when they last; the others are made up.

import std/options
import ../[amounts, games, random]
import ../transfers/[market, wages]

const
  lastDays = 29 ## of a month are never drawn
  mostExtraYears = 3
  leastYears = 2 ## that a contract lasts
  fullSettled = 50
  june = 6

func drawEnd(market: Market; player: Player; years: int; random: var Random): Date =
  ## When a contract ends that is known to last so many years, or not even that.
  let year = if player.joined.isSome:
               max(player.joined.get.year + years, market.game.season + 1 + random.below(3))
             else:
               market.today.year + 1 + ord(player.transferStatus == keptByClub) +
                 random.below(years)
  Date(day: player.aging mod 15 + 1, month: june, year: year)

func demandFirstContract(market: Market; id: PlayerId; club: ClubId;
                         random: var Random): Contract =
  ## What a player has got from his club, without its limits.
  template player: untyped = market.game.players[id]
  result.wage = roundDown(market.demandWage(id, club))
  if player.joined.isSome:
    result.joined = player.joined
    result.joined.get.day = random.below(lastDays)
  var years = 0
  if player.contractEnds.isSome:
    result.ends = player.contractEnds
    result.ends.get.year = max(result.ends.get.year, market.today.year + 1)
  else:
    years = market.countYears(player, player.findOutlook,
                              extraYears = random.below(mostExtraYears + 1))
    result.ends = some(market.drawEnd(player, years, random))
  result.bonuses = market.demandBonuses(player, club)
  result.clauses = market.demandClauses(player, club, years)

func payDemand(market: Market; club: ClubId; demand, limit: float): float =
  ## What a club pays of what a player wants: the rich ones all of it.
  const (fortune, perStanding) = (34e6, 1e5)
  let enough = fortune - perStanding * float(market[club].standing)
  if market[club].funds > enough: demand else: min(demand, limit)

func drawArrival(player: Player; today: Date; random: var Random): Date =
  ## When a player came of whom that is not known: mostly between two seasons.
  const (days, summer, halfYear) = (30, 6, 7)
  func drawWinter(random: var Random): int = random.below(3) + 1
  result.day = random.below(days) + 1
  result.month = if random.isOneIn(3): random.drawWinter else: summer + random.below(halfYear)
  result.year = today.year - 1 - random.below(3)
  if player.transferStatus == keptByClub:
    result.month = if random.isOneIn(2): june else: random.drawWinter
    result.year = today.year

func isNewcomer(player: Player; today: Date): bool =
  ## Has he come so lately that his club does not think of selling him?
  player.joined.get.monthsUntil(today) < 6 + player.settled * 3 div fullSettled

func signFirstContract*(market: var Market; id: PlayerId; random: var Random) =
  ## Give a player a contract with his club. Those who have none are free to go.
  template player: untyped = market.game.players[id]
  let (club, today) = (player.club.get, market.today)
  if some(club) in [market.game.freeTransfer, market.game.schoolboy, market.game.retired]:
    player.isContractOver = true
    return
  let limit = roundDown(market.limitWage(id, club, random))
  var contract = market.demandFirstContract(id, club, random)
  contract.wage = market.payDemand(club, contract.wage, limit)
  player.wage = contract.wage
  player.joined = contract.joined
  player.contractEnds = contract.ends
  player.bonuses = contract.bonuses
  player.clauses = contract.clauses
  player.isContractOver = false
  player.daysOutOfContract = 0
  player.offer = none(Contract)
  if player.joined.isNone: player.joined = some(player.drawArrival(today, random))
  else:
    player.contractEnds.get.year = max(player.joined.get.year + leastYears,
                                       player.contractEnds.get.year)
    if player.isNewcomer(today): player.transferStatus = keptByClub
