## Changes to the deals about players of the running original, which `game_reader.nim` reads.

import io/season_layouts
import original_saves/[game_reader, original_memory]
import sim/transfers/deals

export game_reader

proc writeDeal*(memory: OriginalMemory; number: int; deal: Deal) =
  ## Store a deal that was changed, or one more.
  if number == memory.countDeals: memory.write(dealCount, int16(number + 1))
  var fields = deal
  memory.open(number, isWriting = true).exchange(fields)

proc writeDeals*(memory: OriginalMemory; deals: seq[Deal]) =
  ## Store all of them, and how many there are. What is behind the last one stays.
  memory.write(dealCount, int16(deals.len))
  for number, deal in deals: memory.writeDeal(number, deal)
