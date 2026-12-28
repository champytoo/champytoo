## What a new season brings a club: money from its owners, and more places in its ground.

import std/options
import amounts, club_records, competition_ranks, finances, games, random, teams

type Growth* = object
  ## What a club builds before a season.
  seats*: int
  cost*: float

const
  million = 1e6
  firstYear = 1900
  mostReputation = 20

  # What the owners fill the money of a club up to, at the prices of the first season.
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
  seatPrice = 300 ## and up to this more, which rises with all prices:
  seatPriceRange = 150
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
  let missing = million * game.priceLevel - game.clubs[reserves].countFunds
  if club.countFunds <= missing: return
  let gift = roundDown(missing)
  if gift <= 0: return
  game.clubs[reserves].accounts[otherIncome] += gift
  game.clubs[id].accounts[otherCosts] += gift

func isItsYear(game: Game; club: Club; years: int): bool =
  ## Is this one of the years in which a club gets money?
  club.whim mod years == (game.today.get.year - firstYear) mod years

func findGift(game: Game; id: ClubId; random: var Random): float =
  ## What the owners want to give. It may be nothing or less.
  template club: untyped = game.clubs[id]
  let funds =
    if club.reputation >= famous: famousFunds
    elif club.reputation >= known and game.isItsYear(club, yearsForKnown) and game.isPlayed(id) or
        random.isOneIn(luck) and game.isPlayed(id): fundsByTier[game.findTier(id)]
    elif game.isItsYear(club, yearsForAll) and game.isPlayed(id): usualFunds
    else: return 0
  roundDown(funds * game.priceLevel - club.countFunds)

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
  let price = game.priceLevel
  let costPerSeat = float(random.below(seatPriceRange)) * price + seatPrice
  let cost = price * standPrice * float(seats div manySeats) + float(seats) * costPerSeat
  if club.countFunds < cost - million * price or seats <= 0: return
  game.clubs[id].accounts[otherCosts] += cost
  game.clubs[id].capacity += seats
  game.clubs[id].seats += seats
  some(Growth(seats: seats, cost: cost))
