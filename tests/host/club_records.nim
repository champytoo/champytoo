## What the original notes of the best seasons of clubs.

import io/texts
import original_saves/[name_table, original_memory]
import sim/lists
import computer, processor

const noteBestAt* = 0x2DE5C'u32

func readRecordName*(memory: OriginalMemory; number: int): string =
  ## One of the names of whoever holds a record.
  memory.readText(memory.readNameText(number and 0xFFFF)).decode

proc noteBest*(computer: Computer; id: ClubId) =
  ## See what a club has done better in this season than ever, and tell the person who leads it.
  computer.call(noteBestAt, {eax: int(id)})
