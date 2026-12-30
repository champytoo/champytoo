## What days, weeks and new seasons bring to a club.

import std/options
import ../[games, random, teams]
import ../competitions/competition_ranks
import ../teams/squads
import club_records, finances

# --- Club weeks ---
# What the days bring to a club: tickets, crowds, wages, and the end of each month.

const
  # How many of a hundred followers want a season ticket, for the best division and those below.
  ticketShares = [100, 60, 40, 30]
  mostHolders = (7, 8) ## of all the room
  ticketMonths = 7 .. 9
  leastWatched = 40_000 ## a smaller ground costs as much as one with so much room
  weeksInYear = 52
  ticketPrice = 0.05 ## for each match, at home or away, and each point of a club's standing
  yearlyUpkeep = 150 ## of a ground of `leastWatched`, times the square of the club's standing
  perPlace = 2.5e-5 ## 1 / `leastWatched`
  movedDown = 20 ## by so much a club that has gone down lives above its standing
  inHundreds = 100

type Week* = object
  ## What a club has to know for a week, besides itself.
  crowds*: Crowds
  matches*: int ## that each team of its division plays

func sellSeasonTickets(club: var Club; tier, matches, seasonsBegun: int; random: var Random) =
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
    (float(sold) * float(matches)) * ticketPrice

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
  if game.today.get.month in ticketMonths:
    club.sellSeasonTickets(game.findTier(id), week.matches, game.seasonsBegun, random)
  accounts[otherIncome] += float(club.expectCrowd(week.crowds)) * (1 / weeksInYear)
  for player in club.squadPlayers:
    if not game.players[player].isContractOver: accounts[playerWages] += game.players[player].wage
  let style = club.standing + (if club.hasGoneDown: movedDown else: 0)
  let upkeep = float(style * style * yearlyUpkeep div weeksInYear)
  accounts[otherCosts] += float(max(club.capacity, leastWatched)) * upkeep * perPlace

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

# --- Club years ---
# What a new season brings a club: money from its owners, and more places in its ground.

type Growth* = object
  ## What a club builds before a season.
  seats*: int
  cost*: float

const
  million = 1e6
  firstYear = 1900
  mostReputation = 20

  # What the owners fill the money of a club up to.
  famous = 18 ## the reputation from which a club gets it each year
  known = 14
  (yearsForKnown, yearsForAll) = (3, 5) ## between such years, which are not the same for all clubs
  luck = 250 ## one club in so many gets it in any other year
  (famousFunds, usualFunds) = (20 * million, 2 * million)
  fundsByTier = [10 * million, 5 * million, 1 * million, 0.5 * million]

  # In percent of the capacity.
  crowded = 85 ## the crowds from which a ground is too small
  larger = 130
  (leastPlaces, mostPlaces) = (5000, 80000) ## that are added, and in all
  placesBeyondFans = 25000
  placesPerFollowing = 1750
  fewerPlaces = 200
  seatPrice = 300
  seatPriceRange = 150 ## up to so much more
  manySeats = 10000 ## for each so many a stand costs more
  standPrice = 7_500_000

func beginYear*(club: var Club) =
  ## What it gained in the last season is its reputation now, and all season tickets have run out.
  club.reputation = clamp(club.reputation + club.extraReputation, 1, mostReputation)
  club.extraReputation = 0
  club.ticketHolders = 0

func supportReserves*(game: var Game; id: ClubId) =
  ## Let a club that has more than enough give its reserve team some of it.
  template club: untyped = game.clubs[id]
  if club.reserves.isNone: return
  let reserves = club.reserves.get
  let missing = million - game.clubs[reserves].countFunds
  if club.countFunds <= missing: return
  let gift = roundDown(missing)
  if gift <= 0: return
  game.clubs[reserves].accounts[otherIncome] += gift
  game.clubs[id].accounts[otherCosts] += gift

func isItsYear(game: Game; club: Club; years: int): bool =
  ## Is this one of the years in which a club gets money?
  club.personality mod years == (game.today.get.year - firstYear) mod years

func findGift(game: Game; id: ClubId; random: var Random): float =
  ## What the owners want to give. It may be nothing or less.
  template club: untyped = game.clubs[id]
  let funds =
    if club.reputation >= famous: famousFunds
    elif club.reputation >= known and game.isItsYear(club, yearsForKnown) and game.isPlayed(id) or
        random.isOneIn(luck) and game.isPlayed(id): fundsByTier[game.findTier(id)]
    elif game.isItsYear(club, yearsForAll) and game.isPlayed(id): usualFunds
    else: return 0
  roundDown(funds - club.countFunds)

func receiveGift*(game: var Game; id: ClubId; random: var Random): float =
  ## Let the owners put money into a club, and return how much. A reserve team gets none.
  let gift = game.findGift(id, random)
  if gift <= 0 or game.clubs[id].isReserveTeam: return 0
  game.clubs[id].accounts[otherIncome] += gift
  gift

func hasRisen(club: Club): bool =
  ## Will it play in a higher division than last season?
  club.division.isSome and club.lastDivision.isSome and
    int(club.division.get) < int(club.lastDivision.get)

func mayBuild*(game: Game; id: ClubId): bool =
  ## Does it play in the highest division or come into a higher one?
  game.isPlayed(id) and (game.clubs[id].hasRisen or game.findTier(id) == 0)

func countWantedPlaces(club: Club; id: ClubId): int =
  let forFans = max(int(id) + placesBeyondFans, min(mostPlaces,
      placesPerFollowing * club.following + int(id) - fewerPlaces))
  let wanted = max(club.capacity + leastPlaces, club.capacity * larger div 100)
  max(club.capacity, min(wanted, forFans))

func enlargeGround*(game: var Game; id: ClubId; crowds: Crowds;
                    random: var Random): Option[Growth] =
  ## Let a club build seats if its ground is mostly full and it can pay for them.
  template club: untyped = game.clubs[id]
  if crowds.sum div max(1, crowds.matches) <= club.capacity * crowded div 100: return
  let seats = club.countWantedPlaces(id) - club.capacity
  let costPerSeat = float(random.below(seatPriceRange)) + seatPrice
  let cost = standPrice * float(seats div manySeats) + float(seats) * costPerSeat
  if club.countFunds < cost - million or seats <= 0: return
  game.clubs[id].accounts[otherCosts] += cost
  game.clubs[id].capacity += seats
  game.clubs[id].seats += seats
  some(Growth(seats: seats, cost: cost))
