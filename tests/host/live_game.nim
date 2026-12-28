## The game in the memory of the running original. `game_reader.nim` reads all of it; here, and in
## the modules for clubs, facts and players, are changes to it.

import io/[layouts, records]
import original_saves/[addresses, game_reader, original_memory, record_tables]
import sim/games
import sim/transfers/transfers
import live_clubs, live_facts, live_players
export game_reader, live_clubs, live_facts, live_players

func countCompetitions*(memory: OriginalMemory): int = memory.count(competitionTable)

proc writeCompetition*(memory: OriginalMemory; id: CompetitionId; competition: Competition) =
  var fields = competition
  memory.open(competitionTable, int(id), isWriting = true).exchange(fields)

proc addTransfer*(memory: OriginalMemory; transfer: Transfer; weekday: Weekday) =
  ## Put a transfer behind the others. No test gets as far as there is room for.
  const mostTransfers = 4000
  let number = memory.count(transferTable)
  doAssert number < mostTransfers
  var (fields, day) = (transfer, ord(weekday) + 1)
  let record = memory.open(transferTable, number, isWriting = true)
  record.number 0, uint8, day
  record.exchange fields
  memory.write(transferTable.count.listed, int16(number + 1))

proc forgetTransfers*(memory: OriginalMemory; month: int) =
  ## Take those of a month off the list. The last ones come in their places.
  const monthAt = 2
  let count = memory.count(transferTable)
  var forgotten = 0
  for number in 0 ..< count:
    let (place, size) = transferTable.placeOf(number)
    if int(memory.read(place + monthAt, uint8)) != month: continue
    inc forgotten
    let last = transferTable.placeOf(count - forgotten).address
    memory.writeBytes(place, memory.readBytes(last, size))
  memory.write(transferTable.count.listed, int16(count - forgotten))
