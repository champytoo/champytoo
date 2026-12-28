## Where teams are in the tables of the original's memory.

import std/options
import mode/fixture_office
import original_saves/[addresses, game_reader, original_memory]

const
  tablesAt = 0x152698'u32.listed
  tableSize = 0x67B
  countAt = 2'u32
  teamsAt = 8'u32
  lineSize = 0x42
  (groupsAt, firstTableAt) = (0x4F'u32, 0x51'u32) ## in a competition

func tableStart(number: int): Address = tablesAt + uint32(number * tableSize)

func readTeams*(memory: OriginalMemory; table: int): seq[ClubId] =
  ## The teams of a table, the best one first.
  let start = tableStart(table)
  result = @[]
  for line in 0 ..< int(memory.read(start + countAt, int8)):
    result.add ClubId(memory.read(start + teamsAt + uint32(line * lineSize), int16))

proc writeTeams*(memory: OriginalMemory; table: int; teams: seq[ClubId]) =
  ## Name the teams of a table that has nothing else yet.
  for line, team in teams:
    memory.write(tableStart(table) + teamsAt + uint32(line * lineSize), int16(team))

func findTablePlace*(memory: OriginalMemory; team: ClubId; competition: CompetitionId):
                     Option[TablePlace] =
  ## The place of a team in the tables of a competition.
  let start = competition.placeOf.address
  let first = int(memory.read(start + firstTableAt, int8))
  for group in 0 ..< int(memory.read(start + groupsAt, int8)):
    let place = memory.readTeams(first + group).find(team)
    if place >= 0: return some(TablePlace(group: group, place: place))
  none(TablePlace)
