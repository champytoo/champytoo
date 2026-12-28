## The deals about players in the original's memory.

import ../io/[deal_layouts, records]
import ../sim/transfers/deals
import addresses, original_memory

type Row* = object
  ## Records of the same kind one behind the other.
  start*: Address
  size*: int ## of a record

const
  dealRow* = Row(start: 0xA08168'u32, size: 0x341)
  dealCount* = 0xA3AF24'u32.listed

func `[]`*(row: Row; number: int): Address = row.start.listed + Address(number * row.size)

func open*(memory: OriginalMemory; number: int; isWriting: bool): Record =
  openRecord(memory.place(dealRow[number], dealRow.size), dealRow.size, isWriting)

func countDeals*(memory: OriginalMemory): int = int(memory.read(dealCount, int16))

func readDeal*(memory: OriginalMemory; number: int): Deal =
  memory.open(number, isWriting = false).exchange(result)

func readDeals*(memory: OriginalMemory): seq[Deal] =
  ## All that are going on, in the order in which they began.
  result = @[]
  for number in 0 ..< memory.countDeals: result.add memory.readDeal(number)
