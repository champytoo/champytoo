## The awards of the running original. `award_reader.nim` reads them; here is what changes them.

import io/award_layouts
import original_saves/[award_reader, original_memory]
import sim/[awards, games]
export award_reader

proc closeAwards*(memory: OriginalMemory) =
  ## Put this season's awards before those of the others, and begin with none.
  let past = memory.readBytes(pastSeasonsAt, pastSeasons * annualAwardsSize)
  let latest = memory.readBytes(thisSeasonAt, annualAwardsSize)
  memory.writeBytes(pastSeasonsAt, latest & past)
  memory.writeBytes(thisSeasonAt, newString(annualAwardsSize))

proc writeMonthlyAward*(memory: OriginalMemory; month: int; country: Country; division: int;
                        award: MonthlyAward) =
  let place = monthlyAwardsAt + uint32(monthlyPlace(month, country, division))
  memory.write(place, int16(award.manager))
  memory.write(place + 2, int16(award.club))
