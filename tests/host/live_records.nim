## The crowds of clubs in the memory of the running original.

import io/season_layouts
import original_saves/[history_reader, original_memory]
import sim/clubs/club_records
import sim/matches/contests

export history_reader

func readCrowds*(memory: OriginalMemory; club: ClubId): Crowds =
  memory.openBook(club, isWriting = false).exchange(result)

proc writeCrowds*(memory: OriginalMemory; club: ClubId; crowds: Crowds) =
  var fields = crowds
  memory.openBook(club, isWriting = true).exchange(fields)
