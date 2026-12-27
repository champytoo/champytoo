## How much a club can pay a player for a week.

import std/options
import finances, games, price_divisors, teams

const
  # What a club pays for each ten of its standing, whatever it has, and what it can spend in all.
  usualWages = [250.0, 250, 300, 450, 600, 800, 900, 1000, 1200, 1800, 3000, 5000, 8000, 11_000,
                15_000, 17_500, 20_000, 22_500, 25_000, 30_000, 40_000]
  wageBills = [7000.0, 7000, 7000, 7000, 8500, 10_000, 12_500, 15_000, 17_500, 25_000, 40_000,
               65_000, 100_000, 125_000, 150_000, 175_000, 200_000, 250_000, 300_000, 400_000,
               500_000]
  mostWage = 50_000.0
  leastWage = 100.0
  weeksInYear = 52
  half = 0.5
  lastPlace = 20 ## in whose terms prizes are reckoned
  placeOfNewcomers = 16 ## in a division, from 0
  placeOfUnknown = 11

  # What the television pays for a season.
  televisionMoney = [(englishPremier, 5e6), (italianFirst, 2e6), (spanishFirst, 2e6),
                     (germanFirst, 1e6), (portugueseFirst, 2.5e5), (frenchFirst, 2.5e5),
                     (scottishFirst, 2.5e5)] ## the original forgets the Scottish Premier Division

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

func countBudget(game: Game; club: Club; table: Option[TablePlace]): float =
  ## What a club can spend in a year.
  let division = club.division.get
  result = float(lastPlace - club.guessPlace(table)) * game.competitions[division].placePrize +
    club.countFunds
  for (competition, money) in televisionMoney:
    if game.famous[competition] == division:
      return result + game.priceLevel * money * half

func affordableWage*(game: Game; id: ClubId; table: Option[TablePlace]): float =
  ## The most that a club could pay a new player for a week.
  template club: untyped = game.clubs[id]
  let priceLevel = game.priceLevel
  let divisor = game.priceDivisor(club.nation)
  let level = club.standing div 10
  if game.isPlayed(id):
    var missing = -game.countBudget(club, table) * (1 / weeksInYear)
    for i in 0 ..< club.squadSize: missing += game.players[club.squad[i].get].wage
    let cheap = 1 / divisor
    result = max(usualWages[level] * priceLevel * cheap,
                 wageBills[level] * priceLevel * cheap - missing)
  else: result = max(usualWages[level] * priceLevel / divisor, 0)
  result = max(min(result, priceLevel * mostWage), priceLevel * leastWage)
