## What there is only once in the game of the running original, besides what `fact_reader.nim`
## reads.

import io/layouts
import original_saves/[addresses, fact_reader, original_memory]
import sim/games
export fact_reader

const
  slotAt = 0xA44977'u32

proc writePlayedLeagues*(memory: OriginalMemory; leagues: set[Country]) =
  for country, places in countries: memory.write(places.isPlayed.listed, uint8(country in leagues))

func readPlayedLeagues*(memory: OriginalMemory): set[Country] =
  result = {}
  for country, places in countries:
    if memory.read(places.isPlayed.listed, uint8) != 0: result.incl country

func readSlot*(memory: OriginalMemory): int = memory.readByte(slotAt)
  ## The number of the place where the game is saved.

proc writeDearestTransfer*(memory: OriginalMemory; dearest: FeeRecord) =
  ## Store the record of the world.
  var fields = dearest
  memory.openDearestTransfer(isWriting = true).exchange(fields)

proc countSeason*(memory: OriginalMemory) =
  ## Another season is over.
  memory.write(seasonsBegunAt.listed, uint8(memory.readByte(seasonsBegunAt) + 1))
