## Changes to the deals about players of the running original, which `deal_reader.nim` reads.

import io/deal_layouts
import original_saves/[addresses, deal_reader, original_memory]
import sim/deals
export deal_reader

const
  bidsAt = 0x7
  bidSize = 0xA5
  bidCountAt = 0x340

func bidsOf(deal: int): Row =
  Row(start: dealRow.start + Address(deal * dealRow.size + bidsAt), size: bidSize)

proc writeDeal*(memory: OriginalMemory; number: int; deal: Deal) =
  ## Store a deal that was changed, or one more.
  if number == memory.countDeals: memory.write(dealCount, int16(number + 1))
  var fields = deal
  memory.open(number, isWriting = true).exchange(fields)

proc writeDeals*(memory: OriginalMemory; deals: seq[Deal]) =
  ## Store all of them, and how many there are. What is behind the last one stays.
  memory.write(dealCount, int16(deals.len))
  for number, deal in deals: memory.writeDeal(number, deal)

proc closeGap(memory: OriginalMemory; row: Row; number, count: int) =
  ## Let the records behind one of them follow without it. The last one stays there too, but no
  ## longer counts.
  for i in number ..< count - 1: memory.writeBytes(row[i], memory.readBytes(row[i + 1], row.size))

proc dropFinishedBids*(memory: OriginalMemory; deal: int): bool {.discardable.} =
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
