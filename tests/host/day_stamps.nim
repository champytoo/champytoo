## Notes on how far a day has come, which mean nothing on another day.
##
## Each such note has got a stamp with the day on which it was made.

import original_saves/[addresses, original_memory]

const todayAt = 0xA4496C'u32.listed ## the date in four bytes

proc stampToday*(memory: OriginalMemory; stamp: Address) =
  ## What is noted there holds for today.
  memory.write(stamp, memory.read(todayAt, uint32))

proc clearStamp*(memory: OriginalMemory; stamp: Address) = memory.write(stamp, 0'u32)

func isFromToday*(memory: OriginalMemory; stamp: Address): bool =
  memory.read(stamp, uint32) == memory.read(todayAt, uint32)
