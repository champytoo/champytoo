## What the original leaves behind the end of its lists. It means nothing: whoever makes a list
## longer writes everything that is read of the new item. So both may have something else there.

import host/[guest_memory, layout]

type Row = object
  ## Items of the same kind one behind the other.
  start: Address
  size, most: int
  count: int ## how many of them are used

const
  deals = Row(start: 0xA08168'u32, size: 0x341, most: 200)
  dealCountAt = 0xA3AF24'u32
  (bidsAt, bidCountAt) = (0x7'u32, 0x340'u32) ## in a deal
  (exchangesAt, exchangeCountAt) = (0x10'u32, 0xF'u32) ## in a bid

func place(row: Row; number: int): Address = row.start + uint32(number * row.size)

proc clearRest(memory: GuestMemory; row: Row) =
  let rest = (row.most - row.count) * row.size
  if rest > 0: zeroMem(memory.place(row.place(row.count).listed, rest), rest)

proc clearUnusedDeals*(memory: GuestMemory) =
  ## Forget the deals about players that are over, with their bids and exchanges.
  func countAt(place: Address): int = int(memory.read(place.listed, uint8))
  var used = deals
  used.count = int(memory.read(dealCountAt.listed, int16))
  memory.clearRest(used)
  for number in 0 ..< used.count:
    let deal = used.place(number)
    let bids = Row(start: deal + bidsAt, size: 0xA5, most: 5, count: countAt(deal + bidCountAt))
    memory.clearRest(bids)
    for i in 0 ..< bids.count:
      let bid = bids.place(i)
      memory.clearRest(Row(start: bid + exchangesAt, size: 0x27, most: 3,
                           count: countAt(bid + exchangeCountAt)))
