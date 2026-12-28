## Where the original keeps what is written down of the past: transfers, and careers of players.
## See `records.nim` for the kinds of fields.

import ../sim/[clubs, lists]
import ../sim/players/careers
import ../sim/transfers/transfers
import player_layouts, records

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
