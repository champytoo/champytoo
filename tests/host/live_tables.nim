## Changes to the tables of competitions and to who takes part in them, and questions about them
## that only the rules beside the running original ask.

import std/options
import io/layouts
import original_saves/[competition_reader, original_memory]
import sim/games
import sim/competitions/tables
from original_saves/game_reader import placeOf

export competition_reader

const
  groupsAt = 0x4F'u32 ## in a competition

proc writeEntrants*(memory: OriginalMemory; competition: CompetitionId; teams: seq[ClubId]) =
  let start = competition.placeOf.address
  memory.write(start + entrantCountAt, int8(teams.len))
  for i, team in teams: memory.write(start + entrantsAt + uint32(2 * i), int16(team))

func countGroups*(memory: OriginalMemory; competition: CompetitionId): int =
  int(memory.read(competition.placeOf.address + groupsAt, int8))

proc writeTable*(memory: OriginalMemory; competition: CompetitionId; group: int;
                 table: LeagueTable) =
  ## Keep a table with all its lines.
  let number = memory.findTable(competition, group)
  var fields = table
  memory.open(number, isWriting = true).exchange(fields)
  memory.write(tablesAt + uint32(number * tableSize) + teamsInTableAt, int8(table.lines.len))
  for i, line in fields.lines.mpairs:
    memory.openLine(number, i, isWriting = true).exchange(line)

func readTableOf*(memory: OriginalMemory; competition: CompetitionId; club: ClubId):
                  Option[LeagueTable] =
  ## The table of a competition that a club is in. In groups there is more than one.
  for group in 0 ..< memory.countGroups(competition):
    let table = memory.readTable(competition, group)
    if table.findLine(club).isSome: return some(table)
  none(LeagueTable)
