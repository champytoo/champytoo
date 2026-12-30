## What players want to earn, and what clubs can pay them.

import std/options
import ../[bugs, games, random, teams]
import ../clubs/finances
import market, worth

# --- Wage limits ---
# How much a club can pay a player for a week.

const
  # What a club pays for each ten of its standing, whatever it has, and what it can spend in all.
  usualWages = [250.0, 250, 300, 450, 600, 800, 900, 1000, 1200, 1800, 3000, 5000, 8000, 11_000,
                15_000, 17_500, 20_000, 22_500, 25_000, 30_000, 40_000]
  wageBills = [7000.0, 7000, 7000, 7000, 8500, 10_000, 12_500, 15_000, 17_500, 25_000, 40_000,
               65_000, 100_000, 125_000, 150_000, 175_000, 200_000, 250_000, 300_000, 400_000,
               500_000]
  weeksInYear* = 52
  half = 0.5
  lastPlace = 20 ## in whose terms prizes are reckoned
  placeOfNewcomers = 16 ## in a division, from 0
  placeOfUnknown = 11

type TablePlace* = object
  ## Where a club is in the table of its division.
  matches*, played*: int ## of the season, and so far
  place*: int ## from 0
  expected*: int ## the place that the board expects, from 1

func guessPlace(club: Club; table: Option[TablePlace]): int =
  ## Where a club will end, from 0: the more it has played, the more the table counts.
  if table.isSome:
    let (matches, played) = (table.get.matches, table.get.played)
    ((table.get.expected - 1) * (matches - played) + played * table.get.place) div matches
  elif club.lastPosition == 0: placeOfUnknown
  elif club.division == club.lastDivision: club.lastPosition - 1
  else: placeOfNewcomers

func countBudget(game: Game; club: Club; table: Option[TablePlace]; kept: set[Bug]): float =
  ## What a club can spend in a year.
  let division = club.division.get
  float(lastPlace - club.guessPlace(table)) * game.competitions[division].placePrize +
    club.countFunds + game.moneyFor(division, kept) * half

func affordableWage*(game: Game; id: ClubId; table: Option[TablePlace]; kept: set[Bug]): float =
  ## The most that a club could pay a new player for a week.
  template club: untyped = game.clubs[id]
  let divisor = game.priceDivisor(club.nation)
  let level = club.standing div 10
  if game.isPlayed(id):
    var missing = -game.countBudget(club, table, kept) * (1 / weeksInYear)
    for i in 0 ..< club.squadSize: missing += game.players[club.squad[i].get].wage
    let cheap = 1 / divisor
    result = max(usualWages[level] * cheap,
                 wageBills[level] * cheap - missing)
  else: result = max(usualWages[level] / divisor, 0)
  result = max(min(result, mostWage), leastWage)

# --- Wages ---
# What players want in a contract, and what clubs offer them.
#
# The original has too little room for two of the numbers here. They "overflow": what is below 0
# becomes a lot. So nobodies ask for the wage of a star, and some who can only get worse ask for a
# long contract. A market with `overflowingDemands` keeps that.

const
  # What a player wants for a week where football is richest, for each ten of his level.
  wageOfLevel = [400.0, 500, 600, 800, 1000, 1200, 1500, 2000, 2500, 2800, 3200, 4500, 6000, 8000,
                 14000, 21000, 28000, 34000, 40000, 45000, 50000]
  settledAtHome = 75 ## who has played as much with his team asks for the terms of one who stays

type ContractTerm* = enum
  ## What kind of contract a player asks for.
  forLong, forShort

func seenReputation(market: Market; player: Player): int =
  ## The reputation that counts for his wage. It can be below 0 for somebody without a club.
  if overflowingDemands in market.kept: player.reputation and 0xFF else: player.reputation

func findLevel(reputation: int; player: Player): int =
  ## How good he thinks he is, by his reputation and by what he earns.
  const (factor, share, base) = (12.0, 0.0002, 58.0) # see `expectedFor` in `after_match.nim`
  min(200, max(reputation, int(player.wage * factor * share + base)))

func rateWage(market: Market; player: Player; club: ClubId): float =
  ## What his level is worth in the country of the club.
  let divisor = market.game.priceDivisor(market[club].country)
  let wage = market.seenReputation(player).findLevel(player).interpolate(wageOfLevel, divisor)
  let points = 2 * player.positions[attacker] * (player.attributes[shooting] - 10) + 100
  let standard = clamp(float(market.country(market[club].country).leagueStandard), 10, 15)
  (standard * 10 - 50) * (float(points) * wage * percent) * percent

func lowerForYouth(player: Player; age, reputation: int; wage: float): float =
  ## The young and unknown ask for less.
  const (grownUp, known) = (26, 100)
  let fame = player.caps + 4 * ord(player.callUp) +
             (if reputation > known: (reputation - known) div 5 else: 0)
  let maturity = age + fame
  if maturity >= grownUp: wage
  else: max(wage / max(1, float(32 - maturity * 3 div 2)), wage - 5000)

func countMonthsFree(player: Player; today: Date): int =
  ## How long it is since the last end of June, when contracts end.
  const june = 6
  let isFromLastYear = today.month < june and player.transferStatus == released
  let year = if isFromLastYear: today.year - 1 else: today.year
  Date(year: year, month: june, day: 1).monthsUntil(today)

func leastFor(market: Market; club: ClubId): float =
  ## What a player of a club earns at least.
  let standard = if market[club].isPlayed and market.club(club).division.isSome:
                   market.game.competitions[market.club(club).division.get].standard
                 else: market.country(market[club].country).leagueStandard
  max(float(140 * standard - 800), 200)

func demandWage*(market: Market; id: PlayerId; club: ClubId): float =
  ## What a player wants to earn at a club.
  template player: untyped = market.game.players[id]
  if market.areTied(club, player.club.get): return player.wage
  let least = min(max(player.wage * 0.5, 10_000), player.wage)
  result = player.lowerForYouth(market.age(player), market.seenReputation(player),
                                max(least, market.rateWage(player, club)))
  if player.isContractOver: # with each month he asks for a quarter less, down to a quarter
    let months = player.countMonthsFree(market.today)
    result = max(3, float(12 - 3 * months)) * result * (1 / 12)
  elif player.club == some(club): result = max(player.wage, result)
  result = min(max(result, market.leastFor(club)), mostWage)

func countYears*(market: Market; player: Player; term: ContractTerm;
                 extraYears: range[0 .. 3]): int =
  ## How long he wants a contract to last. The ambitious want a long one, and the old what they get.
  let age = market.age(player)
  let most =
    if age < 20 or age > 30 + (if player.isGoalkeeper: 2 else: 0):
      if term == forLong: extraYears + 3 else: 1
    elif age in 24 .. 27: (if term == forLong: extraYears + 5 else: 3)
    else: (if term == forLong: extraYears + 4 else: 2)
  result = most div 2 + 1 + player.level div 130
  if age < 32 + (if player.canKeepGoal: 2 else: 0):
    let promise = 50 - 5 * (10 * player.level div player.potential)
    result += promise div (age * 12 div 16 - 8)
    if overflowingDemands in market.kept: result = wrapByte(result)
  result = min(max(result, 1), most)

func demandBonuses*(market: Market; player: Player; club: ClubId): set[Bonus] =
  ## The better he and the club are, the more there is to win.
  let (reputation, pull) = (player.reputation, market[club].pull)
  result = {}
  if reputation >= 100 or pull >= 100: result.incl winBonus
  if reputation >= 100 and player.attributes[shooting] >= 13: result.incl goalBonus
  if market[club].tier >= 1: result.incl promotionBonus
  if reputation >= 120 and pull >= 120: result.incl domesticTrophyBonus
  if reputation >= 140 and pull >= 140: result.incl europeanTrophyBonus

func demandClauses*(market: Market; player: Player; club: ClubId;
                    years: int): set[ReleaseClause] =
  ## What has to let him go before the end. It depends on what he may become, and on his age.
  let (age, pull, tier) = (market.age(player), market[club].pull, market[club].tier)
  let fame = player.reputation + player.level
  result = {}
  if player.potential - player.reputation >= 40 and player.potential - pull >= 40 and
      age <= 26 and pull <= 120:
    result.incl bigClubRelease
  if fame >= 280 - 40 * tier:
    result.incl relegationRelease
    if tier >= 1: result.incl nonPromotionRelease
  if age > 30 and player.potential - player.level >= 30: result.incl freeOnExpiry
  if player.potential > 99 and player.attributes[influence] > player.aging mod 10 + 9 and
      age + years > 32:
    result.incl managementRelease

func wishedTerm*(player: Player): ContractTerm =
  if player.settled < settledAtHome: forShort else: forLong

func dayOfEnd*(player: Player; year: int): Date =
  ## When a contract of his ends in a year: always in the first half of June.
  const (june, days) = (6, 15)
  Date(day: player.aging mod days + 1, month: june, year: year)

func demandContract*(market: Market; id: PlayerId; club: ClubId; term: ContractTerm): Contract =
  ## The contract that a player wants from a club.
  template player: untyped = market.game.players[id]
  let years = market.countYears(player, term, extraYears = player.aging mod 4)
  Contract(wage: roundDown(market.demandWage(id, club)),
           ends: some(player.dayOfEnd(market.today.year + years)),
           bonuses: market.demandBonuses(player, club),
           clauses: market.demandClauses(player, club, years))

func acceptsContract*(market: Market; id: PlayerId; club: ClubId; offer: Contract;
                      term: ContractTerm): bool =
  ## Would a player sign what a club offers him?
  template player: untyped = market.game.players[id]
  let wish = market.demandContract(id, club, term)
  let modesty = player.aging mod 25 + (if player.transferStatus == released: 25 else: 0) +
                (if player.hasWorkPermit: 0 else: 33)
  let impatience = player.aging mod 40 * abs(offer.ends.get.year - wish.ends.get.year)
  float(100 - modesty + impatience) * wish.wage * percent <= offer.wage

func payOffer(market: Market; id: PlayerId; club: ClubId; random: var Random): float =
  ## What a club offers one of its own players to keep him. If his contract could end for nothing,
  ## it is what he wants, as long as he is worth more than that costs. With `wrongDayOfOffer` the
  ## day of the week stands for the day of the month.
  template player: untyped = market.game.players[id]
  result = player.wage
  let wish = market.demandContract(id, club, player.wishedTerm)
  if player.wage >= wish.wage or freeOnExpiry notin player.clauses: return
  var start = market.today
  if wrongDayOfOffer in market.kept: start.day = ord(market.game.weekday) + 1
  let cost = float(start.daysUntil(wish.ends.get)) * wish.wage * (1 / 7)
  if market.estimateWorth(id, freeOnContractEnd, some(club), random) > cost: result = wish.wage

func limitWage*(market: Market; id: PlayerId; club: ClubId; random: var Random): float =
  ## The most that a club would pay a player for a week.
  template player: untyped = market.game.players[id]
  let offer = if player.club == some(club): market.payOffer(id, club, random) else: 0.0
  let limit = max(offer, market.club(club).wageLimit)
  max(min(limit, max(player.wage, mostWage)), leastWage)

func fundsToBeGenerous*(standing: int): float =
  ## How much money lets a club pay its players whatever they want. A worse club needs more.
  const (richStanding, fundsPerStanding) = (340, 100_000.0)
  float(richStanding - standing) * fundsPerStanding

func payDemand*(market: Market; club: ClubId; demand, limit: float): float =
  ## What a computer's club pays of what a player wants: the rich ones all of it.
  if market[club].funds > market[club].standing.fundsToBeGenerous: demand else: min(demand, limit)

func offerContract*(market: Market; id: PlayerId; club: ClubId; term: ContractTerm;
                    random: var Random): Contract =
  ## What a computer's club offers a player.
  let limit = roundDown(market.limitWage(id, club, random))
  result = market.demandContract(id, club, term)
  result.wage = market.payDemand(club, result.wage, limit)
