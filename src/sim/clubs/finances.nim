## The money of clubs, and the amounts that people like to name.

import ../[bugs, games, teams]

# --- Finances ---
# What a club has, what the television pays it, and how rich it seems.

const
  # How much a club has to be able to spend to seem a little better than it is, for each ten of its
  # standing.
  impressiveFunds = [1e2, 5e2, 1e3, 1e4, 3e4, 5e4, 6.5e4, 8e4, 1.25e5, 2.5e5, 5e5, 7.5e5, 1.25e6,
                     2.5e6, 5e6, 1e7, 1.2e7, 1.5e7, 2e7, 2.5e7, 3e7]
  mostWealth = 30

  divisionMoney = {englishPremier: 5e6, italianFirst: 2e6, spanishFirst: 2e6, germanFirst: 1e6,
                   portugueseFirst: 2.5e5, frenchFirst: 2.5e5, scottishPremier: 2.5e5}
    ## what the television pays each club for a season

func moneyFor*(game: Game; division: CompetitionId; kept: set[Bug]): float =
  ## What a club gets for having played in a division, or for coming up into it. With
  ## `wrongScottishMoney` the second division of Scotland pays it, and the first one nothing.
  for (famous, money) in divisionMoney:
    let payer = if famous == scottishPremier and wrongScottishMoney in kept: scottishFirst
                else: famous
    if game.famous[payer] == division: return money
  0.0

func profit*(accounts: Accounts): float =
  ## What was earned in a month or a season, less what was spent.
  accounts[seasonTickets] + accounts[gateReceipts] + accounts[prizeMoney] +
    accounts[playerSales] + accounts[otherIncome] - (accounts[playerWages] +
    accounts[playerBonuses] + accounts[playerPurchases] + accounts[otherCosts])

func countFunds*(club: Club): float =
  ## What a club can spend. A national team has no money.
  if club.isNational: 0.0 else: club.accounts.profit + club.cash

func wealth*(club: Club): int =
  ## What its money adds to the standing of a club.
  let expected = impressiveFunds[club.standing div 10]
  clamp(int(club.countFunds / expected), 0, mostWealth)

# --- Amounts ---
# Numbers that are easy to read, such as 250,000 for 257,381.

const
  (leastWage*, mostWage*) = (100.0, 50_000.0) ## of anybody, for a week

  # For amounts below each limit, what they are rounded to.
  steps = [(limit: 1e3, step: 100.0), (1e5, 1e3), (2.5e5, 1e4), (1e6, 2.5e4), (5e6, 1e5),
           (2.5e7, 2.5e5), (1e8, 1e6), (5e8, 1e7), (1e9, 5e7), (5e9, 2e8), (Inf, 5e8)]

func roundDown*(amount: float): float =
  ## A little less, as a number that is easy to read. This does not divide by the step: an amount a
  ## last digit below such a number would come out a whole step lower than in the original.
  for (limit, step) in steps:
    if amount < limit: return step * float(int(amount * (1 / step)))
  0.0

func stepFrom*(amount, step: float): float =
  ## The next such number, in the direction of a step.
  var exact = amount
  result = amount
  while result == amount:
    exact += step
    result = roundDown(exact)
