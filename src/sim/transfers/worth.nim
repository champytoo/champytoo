## What a player is worth, and how good he seems to clubs that would buy him.

import ../[games, random, teams]
import ../clubs/finances
import ../players/skills
import market

# --- Price divisors ---
# How dear football is in each country.

const divisors: array[Country, float] = [
  england: 1.0, scotland: 1.5, germany: 2.0, france: 1.7, italy: 1.2, spain: 1.0,
  netherlands: 2.0, belgium: 2.0, portugal: 2.1]

func priceDivisor*(game: Game; country: Option[ClubId]): float =
  ## By how much everything is cheaper in a country than where football is richest.
  const dearest = 10
  if country.isNone: return float(dearest)
  let league = game.findCountry(country)
  if league.isSome: return divisors[league.get]
  template team: untyped = game.clubs[country.get]
  float(dearest - team.reputation div (2 * max(1, team.developed)))

# --- Worth ---
# What a player is worth, by his level, his age, how much he plays and how long his contract lasts.

type WorthOf* = enum
  ## What is asked for.
  freeOnContractEnd ## what he would bring now, which is less the sooner his contract ends
  asked ## the same, unless his club asks for something else
  untroubled ## without a thought of his contract

const
  # What a player is worth in thousands where football is richest, for each ten of his level.
  worthOfLevel* = [1.0, 40, 75, 150, 250, 600, 900, 1100, 1300, 1500, 1800, 2000, 2500, 3000, 4000,
                  5000, 6000, 7000, 8000, 9000, 10000]
  # The most that an old one is worth, from 29 years on.
  worthOfAge = [7500.0, 5000, 2500, 2000, 1250, 750, 500, 250, 125, 100, 75, 50]
  oldAge = 29
  thousands = 1000.0
  leastWorth = 5.0 ## in thousands, before what is left of his contract counts
  mostWorth = 3e7
  percent* = 0.01
  tenth = 0.1

func whatToPay*(player: Player): WorthOf =
  ## What of his worth a club has to pay: without a contract he brings less.
  if player.isContractOver: freeOnContractEnd else: asked

func misjudge*(market: Market; player: Player; club: Option[ClubId]): int =
  ## How far the computer's manager of a club is wrong about a player. People have to make their own
  ## mistakes.
  if club.isNone or market.club(club.get).manager.isNone or market[club.get].isLedByHuman: return 0
  const middle = 127 # of the numbers that players and managers have of their own
  let manager = market.game.managers[market.club(club.get).manager.get]
  (player.aging - middle) * (manager.personality - middle) mod max(1, 10 - manager.judgement div 20)

func interpolate*(level: int; amounts: openArray[float]; divisor: float): float =
  ## An amount for a level between two that a table has. The order of the steps is the original's,
  ## for the same rounding.
  let lower = level div 10
  let (share, other) = (level - 10 * lower, 10 * (lower + 1) - level)
  let cheap = 1 / divisor
  (amounts[lower] * cheap * float(other) +
   amounts[min(lower + 1, amounts.high)] * cheap * float(share)) * tenth

func priceCountry(market: Market; player: Player; club: Option[ClubId]): Option[ClubId] =
  ## The country whose prices count: the buyer's, or else that where he plays.
  if club.isSome: market[club.get].country
  elif market[player.club.get].isReal: market[player.club.get].country
  else: player.nation

func rateTalent(market: Market; player: Player; club: Option[ClubId]; standing: int): float =
  ## What his skill alone is worth, in thousands, if he plays for a club with this standing.
  let level = clamp(player.level + market.misjudge(player, club), 1, 200)
  let divisor = market.game.priceDivisor(market.priceCountry(player, club))
  let points = 100 + 2 * player.positions[attacker] * (player.attributes[shooting] - 10) -
               5 * player.positions[defender]
  let talent = float(points) * level.interpolate(worthOfLevel, divisor) *
               percent
  (min(float(standing), 140) * 70 * (1 / 90) - 8) * talent * percent

func rateUse(market: Market; player: Player; settled: int): float =
  ## How much of it he shows in his club, in hundredths.
  if not player.hasWorkPermit: max(0.0, float(settled)) * 0.5 + 25
  elif some(market.countryOfPlay(player)) == player.nation or
      player.club == market.game.minorTeam:
    min(max(float(settled), 25), 75) + 25
  else: max(0.0, float(settled)) * 70 * percent + 30

func limitByAge(market: Market; player: Player; worth: float; settled, standing: int): float =
  ## The young who are too good for their club are worth more, and the old less.
  const (youngAge, regular, tooGood) = (25, 75, 20)
  let age = market.age(player)
  result = worth
  if age <= youngAge and settled > regular and player.level - tooGood > standing:
    result = min(2500 + worth, float(settled * 3 div 5 - 35) * worth * tenth)
  let isOldAt = oldAge + (if player.canKeepGoal: keeperYears else: 0)
  if age >= isOldAt:
    result = min(result, worthOfAge[min(age, 40) - isOldAt])

func ageAtContractEnd*(player: Player): int =
  player.born.yearsUntil(player.contractEnds.get(longAgo))

func shareLeft*(market: Market; player: Player; age: int): int =
  ## How much of his worth is left, in hundredths, as he can go for nothing when his contract ends.
  ## That is so for those who play in the European Union and are grown up at an age.
  const (grownUp, safeMonths) = (24, 9)
  if age < grownUp or not market.hasFreeTransfers(market[player.club.get].country): return 100
  if player.isContractOver or player.contractEnds.isNone: return 0
  100 * min(safeMonths, market.today.monthsUntil(player.contractEnds.get)) div safeMonths

func shareLeft(market: Market; player: Player; hasPrice: bool): int =
  ## The same at his age now, but for a price that he already has at the end of his contract.
  market.shareLeft(player, if hasPrice: player.ageAtContractEnd else: market.age(player))

func countSettled(market: Market; player: Player; random: var Random): int =
  ## How much he has played with his team. Of the players of a minor team that is not known, and
  ## another number stands for it each day. With `changedByLooking` it is another each time.
  const (least, others) = (75, 26)
  if player.club == market.game.minorTeam:
    least + (if changedByLooking in market.kept: random.below(others)
             else: (player.aging + market.game.daysPlayed) mod others)
  elif player.isContractOver: 0
  else: player.settled

func estimate(market: Market; player: Player; club: Option[ClubId]; settled: int): float =
  ## What he is worth in thousands.
  let team = player.club.get
  let standing = if some(team) == market.game.minorTeam:
                   (market[player.nation.get].standing div 2 + player.level) div 2
                 else: market[team].standing
  let talent = market.rateTalent(player, club, standing)
  market.limitByAge(player, market.rateUse(player, settled) * talent * percent, settled, standing)

func estimateWorth*(market: Market; id: PlayerId; kind: WorthOf; club: Option[ClubId];
                    random: var Random): float =
  ## What a player is worth in pounds to a club, or to any. With `changedByLooking` chance has a say
  ## for some.
  template player: untyped = market.game.players[id]
  let settled = market.countSettled(player, random)
  if club.isSome and market.areTied(club.get, player.club.get): return 0
  let hasPrice = kind == asked and player.askingPrice != 0
  if kind == asked and player.transferStatus == released: return 0
  var worth = if hasPrice: player.askingPrice * 0.001
              else: market.estimate(player, club, settled)
  worth = max(worth, leastWorth)
  if kind != untroubled:
    worth = float(market.shareLeft(player, hasPrice)) * worth * percent
  min(roundDown(worth * thousands), mostWorth)

# --- Impression ---
# How good a player seems to clubs that would buy him.
#
# They see his reputation and what he may become, how he played this season, and his skills as far
# as these matter where he plays.

type
  Misjudgement* = enum
    ## What the original does wrongly here, if it is to stay.
    noPrime ## it leaves out the age of players in their best years
    skippedSkills ## and each skill that can do as much harm as good, such as stamina
  Effect = tuple
    ## What an attribute takes from a player who has none of it, and gives to one who has all, for
    ## each point that he is worth at a position.
    worst, best: int
  Demand = object
    attribute: Attribute
    effects: array[Position, Effect]

const
  most = 200
  worst = 1
  mostSteadiness = 20
  enoughGames = 20 ## to judge him by this season alone
  seasonEnd = (month: 6, day: 16) ## of the month that follows it
  grownUp = 29
  mostBonus = 35 ## for his skills
  mostDoubt = 20 ## how far he can be from his reputation

func misjudgements*(kept: set[Bug]): set[Misjudgement] =
  ## Those that are to stay.
  result = {}
  if forgottenPrime in kept: result.incl noPrime
  if ignoredSkills in kept: result.incl skippedSkills

func demand(attribute: Attribute; keeper, back, middle, front: Effect): Demand =
  Demand(attribute: attribute, effects: [goalkeeper: keeper, sweeper: (0, 0), defender: back,
         anchor: (0, 0), midfielder: middle, support: (0, 0), attacker: front])

const demands = [
  demand(passing, (-2, 6), (-2, 6), (-10, 10), (-2, 6)),
  demand(tackling, (-10, 0), (-10, 0), (-10, 10), (-2, 6)),
  demand(heading, (-2, 2), (-2, 0), (0, 0), (0, 4)),
  demand(stamina, (0, 0), (-10, 10), (-10, 10), (-10, 10)),
  demand(shooting, (0, 0), (0, 6), (-4, 10), (-10, 4)),
  demand(creativity, (0, 0), (0, 6), (-10, 10), (-4, 10)),
  demand(flair, (0, 0), (0, 6), (0, 8), (0, 10)),
  demand(dribbling, (0, 0), (0, 2), (0, 6), (-4, 10)),
  demand(pace, (0, 2), (-10, 10), (-4, 4), (-10, 10)),
  demand(positioning, (-4, 2), (-10, 0), (-6, 6), (0, 4))]

func growthAtAge(player: Player; age: int; misjudged: set[Misjudgement]): int =
  ## How much better known he gets in a year. The original forgot to say so of those in their best
  ## years, for whom it took any number that was still in its memory.
  const (young, stillYoung, primeEnd, old, veryOld, perYear) = (15, 26, 29, 31, 33, 5)
  let years = age - player.extraYears
  if years >= veryOld: -20
  elif years >= old: -10
  elif age <= stillYoung: young
  elif noPrime in misjudged: 0
  else: min(young, perYear * (primeEnd - years))

func expectedGrowth(game: Game; player: Player; age: int; misjudged: set[Misjudgement]): int =
  ## How much better known he will be by the end of the season.
  let growth = player.growthAtAge(age, misjudged)
  let today = game.today.get
  if today.month == seasonEnd.month or
      today.month == seasonEnd.month + 1 and today.day < seasonEnd.day: return growth
  let months = today.monthsUntil(Date(year: game.season + 1, month: seasonEnd.month, day: 1))
  (12 - months) * growth div 12

func steadiness(game: Game; player: Player; age: int): int =
  ## How much of what he can do he seems to show each time, from 1 to 20: by his nature, and the
  ## more he has played by how well.
  const old = 30
  template has(attribute: Attribute): int = player.attributes[attribute]
  let season = player.domesticSeason + player.europeanSeason
  let rating = season.averageRating.get(game.usualRating)
  let form = clamp((rating - game.usualRating) * 6 div 100 + 10, 1, mostSteadiness)
  let shown = (2 * form + has(influence)) div 3
  let nature = (3 * has(influence) + 2 * has(consistency) + has(determination) +
                has(bigOccasion)) div 7
  result = if season.games >= enoughGames: shown
           else: (shown * season.games + nature * (enoughGames - season.games)) div enoughGames
  let years = age - player.extraYears
  if years >= old: result -= 5 * (years - old + 1)
  result = clamp(result, 1, mostSteadiness)

func effect(player: Player; demand: Demand): Effect =
  ## What an attribute can do to him, by the position where it does most.
  result = (worst: 0, best: 0)
  for position in [goalkeeper, defender, midfielder, attacker]:
    let fit = player.positions[position]
    var effect = demand.effects[position]
    if demand.attribute == heading and position == defender and player.sides[center] == 2:
      effect.worst = -10
    result.worst = min(result.worst, effect.worst * fit)
    result.best = max(result.best, effect.best * fit)

func bonus(player: Player; age: int; misjudged: set[Misjudgement]): int =
  ## What his skills, his character and the number of his places add.
  const (weight, leastPlaces) = (24, 40)
  for demand in demands:
    let (worst, best) = player.effect(demand)
    if skippedSkills in misjudged and best + worst == 0: continue
    let skill = if demand.attribute == pace: player.skill(pace, age)
                else: player.attributes[demand.attribute]
    result += skill * (best - worst) div mostSteadiness + worst
  result += player.attributes[determination] * weight div mostSteadiness +
            (21 - player.attributes[injuryProneness]) * weight div mostSteadiness - weight
  var places = int(player.positions[goalkeeper]) # which counts twice
  for fit in player.positions: places += fit
  for fit in player.sides: places += fit
  clamp((result + (10 * places - leastPlaces) div 6) div 2, -mostBonus, mostBonus)

func seemingLevel*(game: Game; player: Player; misjudged: set[Misjudgement] = {}): int =
  ## How good he seems, from 1 to 200. The younger he is, the more counts what he may become.
  let age = player.age(game.today.get)
  let known = min(player.reputation + game.expectedGrowth(player, age, misjudged), most)
  let promise = if age < grownUp: 5 * (grownUp - age) else: 0
  let best = (known * (100 - promise) + player.potential * promise) div 100
  let steadiness = game.steadiness(player, age)
  let usual = (best * steadiness + best.onBadDay * (mostSteadiness - steadiness)) div mostSteadiness
  let level = min(usual + player.bonus(age, misjudged), player.reputation + mostDoubt)
  clamp(max(level, player.reputation - mostDoubt), worst, most)
