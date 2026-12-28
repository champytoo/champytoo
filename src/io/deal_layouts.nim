## Where the original keeps what in its records of deals about players.

import std/options
import ../sim/games
import ../sim/transfers/deals
import layouts, meanings, records

const
  bidsAt = 0x7
  bidSize = 0xA5
  exchangesAt = 0x10 ## in a bid
  exchangeSize = 0x27

func exchangeLength[T](record: Record; offset: int; items: var seq[T]) =
  ## How many items a list has. Those that a record has room for beyond them stay as they are.
  var count = items.len
  record.number offset, uint8, count
  items.setLen(count)

func exchangeContract(record: Record; start: int; contract: var Option[Contract]) =
  ## The last one that was here, until there is a new one: nothing tells whether it counts yet.
  if record.isWriting and contract.isNone: return
  var fields = contract.get(Contract())
  record.exchange fields, start
  contract = some(fields)

func exchange(record: Record; start: int; exchange: var Exchange) =
  record.link start, exchange.player
  record.link start + 0x2, exchange.replaces
  record.amount start + 0x4, exchange.worth
  record.exchangeContract start + 0xC, exchange.contract

func exchange(record: Record; start: int; bid: var Bid) =
  record.link start, bid.club
  record.date start + 0x2, bid.date
  record.choice start + 0x5, bid.kind
  record.amount start + 0x6, bid.value
  record.flag start + 0xE, bid.isForced
  record.exchangeLength start + 0xF, bid.exchanges
  for i, exchange in bid.exchanges.mpairs:
    record.exchange start + exchangesAt + i * exchangeSize, exchange
  record.link start + 0x85, bid.replaces
  record.number start + 0x87, uint8, bid.eleven
  record.choice start + 0x88, bid.answer
  record.choice start + 0x89, bid.state
  record.exchangeContract start + 0x8A, bid.contract

func exchange*(record: Record; deal: var Deal) =
  record.link 0x0, deal.player
  var stage = ord(deal.stage) + 1
  record.number 0x2, uint8, stage
  deal.stage = meaning(stage - 1, DealStage)
  for stage, wait in deal.waits.mpairs: record.number 0x3 + ord(stage), int8, wait
  record.flag 0x6, deal.isUrgent
  record.exchangeLength 0x340, deal.bids
  for i, bid in deal.bids.mpairs: record.exchange bidsAt + i * bidSize, bid
