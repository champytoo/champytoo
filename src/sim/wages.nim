## What players want to earn, and what clubs pay them.

import amounts, market, price_divisors, random, worth

const
  # What a player wants for a week abroad, for each ten of his level.
  wageOfLevel = [400.0, 500, 600, 800, 1000, 1200, 1500, 2000, 2500, 2800, 3200, 4500, 6000, 8000,
                 14000, 21000, 28000, 34000, 40000, 45000, 50000]
  mostWage = 50_000.0
  leastWage = 100.0
  percent = 0.01
  tenth = 0.1
  settledAtHome = 75 ## who has played as much with his team asks for the terms of one who stays

type Outlook* = enum
  ## What kind of contract a player asks for.
  forLong, forShort

func seenReputation(player: Player): int = player.reputation and 0xFF
  ## The reputation that counts for his wage. The original keeps it in a byte: so somebody with one
  ## below 0 seems to be a star.

func findLevel(player: Player; priceLevel: float): int =
  ## How good he thinks he is, by his reputation and by what he earns.
  min(200, max(player.seenReputation, int(player.wage / priceLevel * 12 * 0.0002 + 58)))

func rateWage(market: Market; player: Player; club: ClubId): float =
  ## What his level is worth in the country of the club.
  let priceLevel = market.game.priceLevel
  let divisor = market.game.priceDivisor(market[club].country)
  let wage = player.findLevel(priceLevel).interpolate(wageOfLevel, priceLevel, divisor)
  let points = 2 * player.positions[attacker] * (player.attributes[shooting] - 10) + 100
  let standard = clamp(float(market.country(market[club].country).leagueStandard), 10, 15)
  (standard * 10 - 50) * (float(points) * wage * percent) * percent

func lowerForYouth(player: Player; age: int; wage, priceLevel: float): float =
  ## The young and unknown ask for less.
  const (grownUp, known) = (26, 100)
  let reputation = player.seenReputation
  let fame = player.caps + 4 * ord(player.callUp) +
             (if reputation > known: (reputation - known) div 5 else: 0)
  let maturity = age + fame
  if maturity >= grownUp: wage
  else: max(wage / max(1, float(32 - maturity * 3 div 2)), wage - priceLevel * 5000)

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
  let priceLevel = market.game.priceLevel
  max(float(140 * standard - 800) * priceLevel, priceLevel * 200)

func demandWage*(market: Market; id: PlayerId; club: ClubId): float =
  ## What a player wants to earn at a club.
  template player: untyped = market.game.players[id]
  if market.areTied(club, player.club.get): return player.wage
  let priceLevel = market.game.priceLevel
  let least = min(max(player.wage * 0.5, priceLevel * 10_000), player.wage)
  result = player.lowerForYouth(market.age(player), max(least, market.rateWage(player, club)),
                                priceLevel)
  if player.isContractOver:
    let months = player.countMonthsFree(market.today)
    result = max(3, float(12 - 3 * months)) * result * (1 / 12)
  elif player.club == some(club): result = max(player.wage, result)
  result = min(max(result, market.leastFor(club)), priceLevel * mostWage)

func countYears*(market: Market; player: Player; outlook: Outlook; whim: range[0 .. 3]): int =
  ## How long he wants a contract to last. The ambitious want a long one, and the old what they get.
  let age = market.age(player)
  let most =
    if age < 20 or age > 30 + (if player.isGoalkeeper: 2 else: 0):
      if outlook == forLong: whim + 3 else: 1
    elif age in 24 .. 27: (if outlook == forLong: whim + 5 else: 3)
    else: (if outlook == forLong: whim + 4 else: 2)
  result = most div 2 + 1 + player.level div 130
  if age < 32 + (if player.positions[goalkeeper] > 0: 2 else: 0):
    let promise = 50 - 5 * (10 * player.level div player.potential)
    result = wrapByte(result + promise div (age * 12 div 16 - 8))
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

func findOutlook*(player: Player): Outlook =
  if player.settled < settledAtHome: forShort else: forLong

func demandContract*(market: Market; id: PlayerId; club: ClubId; outlook: Outlook): Contract =
  ## The contract that a player wants from a club.
  template player: untyped = market.game.players[id]
  let years = market.countYears(player, outlook, whim = player.aging mod 4)
  Contract(wage: roundDown(market.demandWage(id, club)),
           ends: some(Date(day: player.aging mod 15 + 1, month: 6,
                           year: market.today.year + years)),
           bonuses: market.demandBonuses(player, club),
           clauses: market.demandClauses(player, club, years))

func acceptsContract*(market: Market; id: PlayerId; club: ClubId; offer: Contract;
                      outlook: Outlook): bool =
  ## Would a player sign what a club offers him?
  template player: untyped = market.game.players[id]
  let wish = market.demandContract(id, club, outlook)
  let modesty = player.aging mod 25 + (if player.transferStatus == released: 25 else: 0) +
                (if player.hasWorkPermit: 0 else: 33)
  let impatience = player.aging mod 40 * abs(offer.ends.get.year - wish.ends.get.year)
  float(100 - modesty + impatience) * wish.wage * percent <= offer.wage

func payOffer(market: Market; id: PlayerId; club: ClubId; random: var Random): float =
  ## What a club offers one of its own players to keep him. If his contract could end for nothing,
  ## it is what he wants, as long as he is worth more than that costs.
  template player: untyped = market.game.players[id]
  result = player.wage
  let wish = market.demandContract(id, club, player.findOutlook)
  if player.wage >= wish.wage or freeOnExpiry notin player.clauses: return
  # The original takes the day of the week for the day of the month.
  let start = Date(day: ord(market.game.weekday) + 1, month: market.today.month,
                   year: market.today.year)
  let cost = float(start.daysUntil(wish.ends.get)) * wish.wage * (1 / 7)
  if market.estimateWorth(id, freeOnContractEnd, some(club), random) > cost: result = wish.wage

func limitWage*(market: Market; id: PlayerId; club: ClubId; random: var Random): float =
  ## The most that a club would pay a player for a week.
  template player: untyped = market.game.players[id]
  let priceLevel = market.game.priceLevel
  let offer = if player.club == some(club): market.payOffer(id, club, random) else: 0.0
  let limit = max(offer, market.club(club).wageLimit)
  max(min(limit, max(player.wage, priceLevel * mostWage)), priceLevel * leastWage)

func offerContract*(market: Market; id: PlayerId; club: ClubId; outlook: Outlook;
                    random: var Random): Contract =
  ## What a computer's club offers a player. The rich ones give him what he wants.
  const (richStanding, fundsPerStanding) = (340, 100_000.0)
  let limit = roundDown(market.limitWage(id, club, random))
  result = market.demandContract(id, club, outlook)
  let enough = float(richStanding - market[club].standing) * fundsPerStanding
  if market[club].funds <= enough * market.game.priceLevel: result.wage = min(result.wage, limit)
