## The money of clubs.

import ../[bugs, games, teams]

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

func balance*(accounts: array[Account, float]): float =
  ## What a month has brought so far.
  accounts[seasonTickets] + accounts[gateReceipts] + accounts[prizeMoney] +
    accounts[playerSales] + accounts[otherIncome] - (accounts[playerWages] +
    accounts[playerBonuses] + accounts[playerPurchases] + accounts[otherCosts])

func countFunds*(club: Club): float =
  ## What a club can spend. A national team has no money.
  if club.isNational: 0.0 else: club.accounts.balance + club.cash

func wealth*(club: Club): int =
  ## What its money adds to the standing of a club.
  let expected = impressiveFunds[club.standing div 10]
  clamp(int(club.countFunds / expected), 0, mostWealth)
