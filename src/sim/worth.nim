## What a player is worth.

import amounts, market, random

type WorthOf* = enum
  ## What is asked for.
  freeOnContractEnd ## what he would bring now, which is less the sooner his contract ends
  asked ## the same, unless his club asks for something else
  untroubled ## without a thought of his contract

const
  # What a player is worth abroad in thousands, for each ten of his level.
  worthOfLevel = [1.0, 40, 75, 150, 250, 600, 900, 1100, 1300, 1500, 1800, 2000, 2500, 3000, 4000,
                  5000, 6000, 7000, 8000, 9000, 10000]
  # The most that an old one is worth, from 29 years on.
  worthOfAge = [7500.0, 5000, 2500, 2000, 1250, 750, 500, 250, 125, 100, 75, 50]
  oldAge = 29
  goalkeeperYears = 2 ## that goalkeepers last longer
  thousands = 1000.0
  mostWorth = 3e7
  percent = 0.01
  tenth = 0.1

func misjudge*(market: Market; player: Player; club: Option[ClubId]): int =
  ## How far the computer's manager of a club is wrong about a player. People have to make their own
  ## mistakes.
  if club.isNone or market.club(club.get).manager.isNone or market[club.get].isLedByHuman: return
  let manager = market.game.managers[market.club(club.get).manager.get]
  (player.aging - 127) * (manager.whim - 127) mod max(1, 10 - manager.judgement div 20)

func priceDivisor*(market: Market; country: Option[ClubId]): float =
  ## By how much everything is cheaper in a country than where football is richest.
  for (league, divisor) in [(england, 1.0), (spain, 1.0), (portugal, 2.1), (france, 1.7),
                            (italy, 1.2), (germany, 2.0), (belgium, 2.0), (netherlands, 2.0),
                            (scotland, 1.5)]:
    if country == some(market.game.leagues[league].nations[0]): return divisor
  let team = market.country(country)
  float(10 - team.reputation div (2 * max(1, team.developed)))

func interpolate*(level: int; amounts: openArray[float]; priceLevel, divisor: float): float =
  ## An amount for a level between two that a table has. The order of the steps is the original's,
  ## for the same rounding.
  let lower = level div 10
  let (share, other) = (level - 10 * lower, 10 * (lower + 1) - level)
  let cheap = 1 / divisor
  (amounts[lower] * priceLevel * cheap * float(other) +
   amounts[min(lower + 1, amounts.high)] * priceLevel * cheap * float(share)) * tenth

func priceCountry*(market: Market; player: Player; club: Option[ClubId]): Option[ClubId] =
  ## The country whose prices count: the buyer's, or else that where he plays.
  if club.isSome: market[club.get].country
  elif market[player.club.get].isReal: market[player.club.get].country
  else: player.nation

func rateTalent(market: Market; player: Player; club: Option[ClubId]; standing: int): float =
  ## What his skill alone is worth, in thousands, if he plays for a club with this standing.
  let level = clamp(player.level + market.misjudge(player, club), 1, 200)
  let divisor = market.priceDivisor(market.priceCountry(player, club))
  let points = 100 + 2 * player.positions[attacker] * (player.attributes[shooting] - 10) -
               5 * player.positions[defender]
  let talent = float(points) * level.interpolate(worthOfLevel, market.game.priceLevel, divisor) *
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
  let priceLevel = market.game.priceLevel
  result = worth
  if age <= youngAge and settled > regular and player.level - tooGood > standing:
    result = min(priceLevel * 2500 + worth, float(settled * 3 div 5 - 35) * worth * tenth)
  let isOldAt = oldAge + (if player.positions[goalkeeper] > 0: goalkeeperYears else: 0)
  if age >= isOldAt:
    result = min(result, worthOfAge[min(age, 40) - isOldAt] * priceLevel)

func keepsShare(market: Market; player: Player; hasPrice: bool): int =
  ## How much of his worth is left, in hundredths, as he can go for nothing when his contract ends.
  ## That is so for grown-ups who play in the European Union.
  const (grownUp, safeMonths) = (24, 9)
  var age = if hasPrice: 0 else: market.age(player)
  if age == 0: age = player.born.yearsUntil(player.contractEnds.get(Date(year: 1900)))
  if age < grownUp or not market.hasFreeTransfers(market[player.club.get].country): return 100
  if player.isContractOver or player.contractEnds.isNone: return 0
  100 * min(safeMonths, market.today.monthsUntil(player.contractEnds.get)) div safeMonths

func countSettled(market: Market; player: Player; random: var Random): int =
  ## How much he has played with his team. Of the players of a minor team that is not known.
  if player.club == market.game.minorTeam: 75 + random.below(26)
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
  ## What a player is worth in pounds to a club, or to any. Chance has a say for some.
  template player: untyped = market.game.players[id]
  let settled = market.countSettled(player, random)
  if club.isSome and market.areTied(club.get, player.club.get): return 0
  let hasPrice = kind == asked and player.askingPrice != 0
  if kind == asked and player.transferStatus == released: return 0
  var worth = if hasPrice: player.askingPrice * 0.001
              else: market.estimate(player, club, settled)
  worth = max(worth, 5)
  if kind != untroubled:
    worth = float(market.keepsShare(player, hasPrice)) * worth * percent
  min(roundDown(worth * thousands), mostWorth * market.game.priceLevel)
