## The deals about players in the original's memory.

import ../io/[deal_layouts, records]
import ../sim/deals
import guest_memory, layout

type Row = object
  ## Records of the same kind one behind the other.
  start: Address
  size: int ## of a record

const
  dealRow = Row(start: 0xA08168'u32, size: 0x341)
  dealCount = 0xA3AF24'u32.listed
  bidsAt = 0x7
  bidSize = 0xA5
  bidCountAt = 0x340

func `[]`(row: Row; number: int): Address = row.start.listed + Address(number * row.size)

func open(memory: GuestMemory; number: int; isWriting: bool): Record =
  openRecord(memory.place(dealRow[number], dealRow.size), dealRow.size, isWriting)

func countDeals*(memory: GuestMemory): int = int(memory.read(dealCount, int16))

func bidsOf(deal: int): Row =
  Row(start: dealRow.start + Address(deal * dealRow.size + bidsAt), size: bidSize)

func readDeal*(memory: GuestMemory; number: int): Deal =
  memory.open(number, isWriting = false).exchange(result)

func readDeals*(memory: GuestMemory): seq[Deal] =
  ## All that are going on, in the order in which they began.
  result = @[]
  for number in 0 ..< memory.countDeals: result.add memory.readDeal(number)

proc writeDeal*(memory: GuestMemory; number: int; deal: Deal) =
  ## Store a deal that was changed, or one more.
  if number == memory.countDeals: memory.write(dealCount, int16(number + 1))
  var fields = deal
  memory.open(number, isWriting = true).exchange(fields)

proc writeDeals*(memory: GuestMemory; deals: seq[Deal]) =
  ## Store all of them, and how many there are. What is behind the last one stays.
  memory.write(dealCount, int16(deals.len))
  for number, deal in deals: memory.writeDeal(number, deal)

proc closeGap(memory: GuestMemory; row: Row; number, count: int) =
  ## Let the records behind one of them follow without it. The last one stays there too, but no
  ## longer counts.
  for i in number ..< count - 1: memory.writeBytes(row[i], memory.readBytes(row[i + 1], row.size))

proc dropFinishedBids*(memory: GuestMemory; deal: int): bool {.discardable.} =
  ## Take out the bids that are not active any more, and the deal too if none is left. Returns
  ## whether it is still there.
  let bidCount = dealRow[deal] + bidCountAt
  template bids: seq[Bid] = memory.readDeal(deal).bids
  var number = 0
  while number < bids.len:
    if bids[number].state == active: inc number
    else:
      memory.closeGap(bidsOf(deal), number, bids.len)
      memory.write(bidCount, uint8(bids.len - 1))
      if bids.len == 0:
        memory.closeGap(dealRow, deal, memory.countDeals)
        memory.write(dealCount, int16(memory.countDeals - 1))
        return false
  true
