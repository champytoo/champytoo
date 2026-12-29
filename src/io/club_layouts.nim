## Where the original keeps what in the records of clubs, of those who lead them, and of the past.

import std/options
import ../sim/[clubs, games, lists]
import ../sim/players/careers
import ../sim/transfers/transfers
import player_layouts, records

# --- History layouts ---
# Where the original keeps what is written down of the past: transfers, and careers of players.
# See `records.nim` for the kinds of fields.

const mostSeasons* = 30 ## in the career of a player. The original forgets what came before those.

func exchangeFeeOrigin*(record: Record; offset: int; arrival: var Arrival) =
  ## Who set the fee, where -1 stands for a player who was given in exchange.
  const (byClubs, byTribunal, inExchange) = (0, 1, -1)
  var origin = if arrival.isInExchange: inExchange
               elif arrival.isByTribunal: byTribunal
               else: byClubs
  record.number offset, int8, origin
  arrival.isInExchange = origin == inExchange
  arrival.isByTribunal = origin != byClubs

func exchange*(record: Record; season: var CareerSeason) =
  ## A season of a career. The year is counted from 1900.
  const firstYear = 1900
  var year = season.year - firstYear
  record.number 0x0, uint8, year
  season.year = firstYear + year
  record.link 0x1, season.club
  record.flag 0x3, season.isArrival
  record.choice 0x4, season.arrival.kind
  record.amount 0x5, season.arrival.fee
  record.exchangeFeeOrigin 0xD, season.arrival
  record.number 0xE, int8, season.arrival.exchanges
  record.exchangeSeason 0xF, season.record

func exchange*(record: Record; dearest: var FeeRecord; start = 0) =
  ## The dearest transfer, somewhere in a record.
  record.date start, dearest.date
  record.number start + 0x3, int32, dearest.firstName
  record.number start + 0x7, int32, dearest.secondName
  record.link start + 0xB, dearest.otherClub
  record.link start + 0xD, dearest.newClub
  record.amount start + 0xF, dearest.fee
  record.number start + 0x17, uint8, dearest.tribunals
  record.number start + 0x18, uint8, dearest.exchanges

func exchange*(record: Record; transfer: var Transfer) =
  record.date 0x1, transfer.date
  record.link 0x4, transfer.player
  record.link 0x6, transfer.oldClub
  record.link 0x8, transfer.newClub
  record.choice 0xA, transfer.kind
  record.amount 0xB, transfer.fee
  record.flag 0x13, transfer.isByTribunal
  record.number 0x14, uint8, transfer.exchanges

# --- Club layouts ---
# Where the original keeps what in the records of clubs and of those who lead them. See
# `records.nim` for the kinds of fields.

const firstContinent = 1100 ## in the place of the number of a country

func toContinent*(number: int): Option[Continent] =
  ## The continent that a number means where one could also be a country's.
  Continent.numbered(number - firstContinent)

func exchangeCountry(record: Record; club: var Club) =
  ## Where a team belongs: a club to a country, a country to a continent.
  var number = if club.continent.isSome: firstContinent + ord(club.continent.get)
               elif club.nation.isSome: int(club.nation.get)
               else: -1
  record.number 0x1C, int16, number
  club.continent = number.toContinent
  club.nation = if club.continent.isNone and number >= 0: some(ClubId(number)) else: none(ClubId)

func exchangeTeam(record: Record; club: var Club) =
  ## Who plays, and how.
  for i, player in club.squad.mpairs: record.link 0xDA + 2 * i, player
  record.number 0x120, uint8, club.squadSize
  record.number 0x121, int8, club.missing
  record.number 0x122, uint8, club.squadQuality
  record.number 0x123, int8, club.borrowed
  record.number 0x124, uint8, club.borrowedThisSeason
  for number, shirt in club.shirts.mpairs:
    let start = 0x125 + 4 * (number - 1)
    record.link start, shirt.wearer
    record.number start + 2, uint8, shirt.place
    record.number start + 3, uint8, shirt.run
  record.number 0x165, uint8, club.currentFormation
  record.number 0x166, uint8, club.currentStyle
  record.number 0x167, uint8, club.captain
  record.flag 0x168, club.isCaptainChosen
  record.number 0x169, int16, club.corners
  record.number 0x16B, int16, club.penalties
  for i, shirt in club.nextPenalties.mpairs: record.number 0x16D + 2 * i, int16, shirt
  record.number 0x175, int16, club.freeKicks
  record.choice 0x177, club.matchPhase
  record.number 0x178, int8, club.lastWish

func exchangeShortlist*(record: Record; club: var Club) =
  ## Only whom it may want.
  for i, place in club.shortlist.mpairs:
    record.link 0x179 + 5 * i, place.player
    record.link 0x17B + 5 * i, place.insteadOf
    record.number 0x17D + 5 * i, int8, place.importance

func exchange(record: Record; start: int; accounts: var Accounts) =
  for account, amount in accounts.mpairs: record.amount start + 8 * ord(account), amount

func exchange*(record: Record; club: var Club) =
  ## All fields of a team but its names.
  record.exchangeCountry club
  record.number 0x1E, int16, club.region
  record.number 0x20, int16, club.developed
  record.number 0x22, uint8, club.x
  record.number 0x23, uint8, club.y
  record.flag 0x24, club.isInEuropeanUnion
  record.link 0x25, club.manager
  record.link 0x27, club.lastManager
  record.number 0x29, int8, club.monthsInCharge
  record.overflowing 0x2A, club.matchesToProve
  record.number 0x2B, int8, club.daysVacant
  record.number 0x2C, int16, club.confidence
  record.number 0x2E, int16, club.pastConfidence
  record.number 0x30, int16, club.trust
  record.colors 0x34, club.homeColors
  record.colors 0x38, club.awayColors
  record.number 0x3C, int8, club.reputation
  record.number 0x3D, uint8, club.blend
  record.number 0x3E, int8, club.extraReputation
  record.number 0x3F, uint8, club.leagueStandard
  record.number 0x40, uint8, club.formation
  record.number 0x41, uint8, club.style
  record.number 0x43, uint8, club.bidInterval
  record.flag 0x44, club.isReserveTeam
  record.number 0x45, int32, club.capacity
  record.number 0x49, int32, club.seats
  record.number 0x4D, int16, club.following
  record.flag 0x4F, club.isUnder21
  record.link 0x51, club.reserves
  record.number 0x53, int32, club.ticketHolders
  record.amount 0x57, club.cash
  record.amount 0x5F, club.wageLimit
  record.shortLink 0x67, club.division
  record.shortLink 0x68, club.lastDivision
  record.number 0x69, uint8, club.lastPosition
  record.number 0x81, int32, club.europeanPoints
  for i in 0 .. high(Form):
    record.number 0x99 + i, int8, club.homeForm[i]
    record.number 0x9E + i, int8, club.awayForm[i]
  record.number 0xA3, int8, club.recentForm
  record.number 0xD8, int8, club.matchesPlayed
  record.number 0xD9, int8, club.cancelledFriendlies
  record.exchangeTeam club
  record.exchangeShortlist club
  for i, scout in club.scouts.mpairs:
    record.number 0x1C9 + 2 * i, uint8, scout.skill
    record.number 0x1CA + 2 * i, uint8, scout.personality
  record.exchange 0x1D3, club.accounts
  record.exchange 0x223, club.lastMonth
  record.exchange 0x273, club.thisSeason
  record.exchange 0x2C3, club.lastSeason
  record.season 0x313, club.newest.season
  record.shortLink 0x315, club.newest.division
  record.number 0x316, uint8, club.newest.place
  record.exchange club.dearestPurchase, 0x434
  record.exchange club.dearestSale, 0x44D
  record.amount 0x596, club.transferRecord
  record.number 0x5B9, uint8, club.personality

func exchangeHuman(record: Record; manager: var Manager) =
  ## Who plays as this manager. A special number says that somebody did.
  const (retired, nobody) = (254, 255)
  var number = if manager.human.isSome: int(manager.human.get)
               elif manager.hasRetired: retired
               else: nobody
  record.number 0x17, uint8, number
  manager.hasRetired = number == retired
  manager.human = if number in [retired, nobody]: none(HumanId) else: some(HumanId(number))

func exchange*(record: Record; manager: var Manager) =
  ## All fields of a manager but the names.
  record.link 0x8, manager.nation
  record.link 0xA, manager.favoriteClub
  record.link 0xC, manager.club
  record.link 0xE, manager.nationalTeam
  record.link 0x10, manager.lastClub
  record.link 0x12, manager.lastNationalTeam
  record.link 0x14, manager.player
  record.number 0x16, uint8, manager.yearsInGame
  record.exchangeHuman manager
  record.number 0x18, uint8, manager.reputation
  record.number 0x19, uint8, manager.personality
  record.number 0x1A, uint8, manager.motivation
  record.number 0x1B, uint8, manager.judgement
  record.number 0x1C, int8, manager.grudges
  record.number 0x1D, uint8, manager.formation
  record.number 0x1E, uint8, manager.style
  record.number 0x1F, int32, manager.points
  record.number 0x23, int32, manager.monthPoints

func exchange*(record: Record; human: var Human) =
  record.link 0x0, human.manager
  record.flag 0x11FA, human.isOnHoliday
