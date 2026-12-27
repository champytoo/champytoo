## What the days bring to a club: tickets, crowds, wages, and the end of each month.

import std/options
import club_records, competition_ranks, games, random

const
  # How many of a hundred followers want a season ticket, for the best division and those below.
  ticketShares = [100, 60, 40, 30]
  mostHolders = (7, 8) ## of all the room
  ticketMonths = 7 .. 9
  leastWatched = 40_000 ## a smaller ground costs as much as one with so much room
  weeksInYear = 52
  movedDown = 20 ## by so much a club that has gone down lives above its standing
  inHundreds = 100

type Week* = object
  ## What a club has to know for a week, besides itself.
  crowds*: Crowds
  matches*: int ## that each team of its division plays

func sellSeasonTickets(club: var Club; tier, matches, seasonsBegun: int; priceLevel: float;
                       random: var Random) =
  ## Before the season and in its first weeks, more fans pay for all matches. The happier the board,
  ## the more there are.
  let mood = clamp(max(club.confidence, club.pastConfidence), 1, mostConfidence) div 10
  let wanted = min(ticketShares[tier] * (club.following * clamp(mood, 250, 750)) div inHundreds,
                   club.capacity * mostHolders[0] div mostHolders[1])
  if club.ticketHolders >= wanted: return
  let missing = (wanted - club.ticketHolders) div (if seasonsBegun == 1: 1 else: 3)
  let sold = missing * (random.below(10) + 95) div inHundreds
  club.ticketHolders += sold
  club.accounts[seasonTickets] += float(club.standing) *
    (float(sold) * priceLevel * float(matches)) * 0.05

func expectCrowd(club: Club; crowds: Crowds): int =
  ## How many come to a match, as far as one can tell from this season.
  const enough = 10 ## matches
  let average = if crowds.matches == 0: club.capacity else: crowds.sum div crowds.matches
  if crowds.matches >= enough: average
  else: (crowds.matches * average + club.capacity * (enough - crowds.matches)) div enough

func hasGoneDown(club: Club): bool =
  ## Was its last division a better one? The original goes by the numbers of the competitions, so it
  ## is wrong now and then.
  const none = CompetitionId(-1)
  int(club.lastDivision.get(none)) < int(club.division.get(none))

func payWeek*(game: var Game; id: ClubId; week: Week; random: var Random) =
  ## What a club earns and pays every Sunday.
  template club: untyped = game.clubs[id]
  template accounts: untyped = game.clubs[id].accounts
  let priceLevel = game.priceLevel
  if game.today.get.month in ticketMonths:
    club.sellSeasonTickets(game.findTier(id), week.matches, game.seasonsBegun, priceLevel, random)
  accounts[otherIncome] += float(club.expectCrowd(week.crowds)) * priceLevel * (1 / weeksInYear)
  for i in 0 ..< club.squadSize:
    let player = club.squad[i].get
    if not game.players[player].isContractOver: accounts[playerWages] += game.players[player].wage
  let style = club.standing + (if club.hasGoneDown: movedDown else: 0)
  let upkeep = float(style * style * 150 div weeksInYear) * priceLevel
  accounts[otherCosts] += float(max(club.capacity, leastWatched)) * upkeep * 2.5e-5

func closeMonth*(club: var Club; isPlayed: bool) =
  ## At the end of a month its accounts go into those of the season. The daily life of clubs whose
  ## league is not played costs nothing and brings nothing: only transfers count for them.
  template take(account: Account) = club.cash += club.accounts[account]
  template pay(account: Account) = club.cash -= club.accounts[account]
  if isPlayed:
    for account in [seasonTickets, gateReceipts, prizeMoney, otherIncome]: take account
    for account in [playerWages, playerBonuses, otherCosts]: pay account
  take playerSales
  pay playerPurchases
  for account in Account:
    club.thisSeason[account] += club.accounts[account]
  club.lastMonth = club.accounts
  reset club.accounts

func adjustWageLimit*(club: var Club; affordable: float) =
  ## Every day the limit moves a little to what the club could pay.
  club.wageLimit = (club.wageLimit * 49 + affordable) * 0.02
