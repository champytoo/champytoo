## The crowds of clubs in the memory of the running original.

import io/club_record_layouts
import original_saves/[original_memory, season_reader]
import sim/clubs/club_records
import sim/matches/contests
export season_reader

func readCrowds*(memory: OriginalMemory; club: ClubId): Crowds =
  memory.openBook(club, isWriting = false).exchange(result)

proc writeCrowds*(memory: OriginalMemory; club: ClubId; crowds: Crowds) =
  var fields = crowds
  memory.openBook(club, isWriting = true).exchange(fields)
