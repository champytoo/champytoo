## The draws of cups while the original runs. `draw_reader.nim` has what a saved game shows of them.

import std/options
import original_saves/[addresses, draw_reader, game_reader, original_memory]
import sim/[competition_past, cup_draws, entered_competitions, games]
export draw_reader

const
  (roundAt, lastMatchAt) = (0x5CF'u32, 0x5D1'u32)
  (lastWinnerAt, lastSecondAt) = (0x5D7'u32, 0x5D9'u32)
  nothing = -1'i16

proc clearDraw*(memory: OriginalMemory; competition: CompetitionId) =
  ## Let a competition begin anew.
  for offset in [seedCountAt, enteredAt, roundAt, teamCountAt, lastMatchAt]:
    memory.write(competition.placeOf.address + offset, 0'u8)

proc enterDraw*(memory: OriginalMemory; competition: CompetitionId; teams: seq[ClubId]) =
  ## Put teams behind those that wait to be drawn.
  let start = competition.placeOf.address
  for team in teams:
    let count = memory.read(start + teamCountAt, uint8)
    for column in DrawColumn:
      memory.write(start + columns[column] + 2 * uint32(count),
                   if column == homeTeams: int16(team) else: nothing)
    memory.write(start + teamCountAt, count + 1)
    memory.write(start + enteredAt, memory.read(start + enteredAt, uint8) + 1)

proc endDraws*(memory: OriginalMemory; cup: CompetitionId) =
  memory.write(cup.placeOf.address + teamCountAt, 0'u8)

proc beginRound*(memory: OriginalMemory; cup: CompetitionId; round: int) =
  let start = cup.placeOf.address
  memory.write(start + teamCountAt, int8(memory.countTeams(cup) div 2))
  memory.write(start + roundAt, int8(round))

func readTies*(memory: OriginalMemory; cup: CompetitionId): seq[Tie] =
  result = @[]
  for line in 0 ..< memory.countTeams(cup) div 2: result.add memory.readTie(cup, line)

func isInRound*(memory: OriginalMemory; team: ClubId; cup: CompetitionId): bool =
  ## Is a team in the current round of a cup?
  var competition: Competition
  memory.refresh(cup, competition)
  memory.readDraw(cup).hasInRound(competition, team)

func readContenders*(memory: OriginalMemory; cup: CompetitionId): seq[Contender] =
  ## Each is where the tie was that it comes from.
  result = @[]
  for line in 0 ..< memory.countTeams(cup): result.add memory.readTie(cup, line).keepDrawn

proc putFirst*(memory: OriginalMemory; cup: CompetitionId; winner, loser: ClubId; count: int) =
  ## Among the first teams of a draw, let the winner have the better one of the two places. If one
  ## is not there, it counts as the very first.
  var places: array[2, Address]
  for i, team in [winner, loser]:
    places[i] = cup.cell(homeTeams, 0)
    for line in 0 ..< count:
      let place = cup.cell(homeTeams, line)
      if memory.read(place, int16) == int16(team): places[i] = place
  let (winnersPlace, losersPlace) = (places[0], places[1])
  if winnersPlace <= losersPlace: return
  memory.write(losersPlace, int16(winner))
  memory.write(winnersPlace, int16(loser))

proc storeTies*(memory: OriginalMemory; cup: CompetitionId; ties: seq[Tie]) =
  ## Keep who meets whom. The mark of a match that is arranged stays where it is.
  for line, tie in ties:
    let teams: array[DrawColumn, Option[ClubId]] =
      [tie.home.team, tie.home.other, tie.away.team, tie.away.other]
    for column, team in teams:
      let place = cup.cell(column, line)
      if tie.isArranged and memory.read(place, int16) == arranged: continue
      memory.write(place, if team.isSome: int16(team.get) else: nothing)

proc noteArranged*(memory: OriginalMemory; cup: CompetitionId; tie: int) =
  memory.write(cup.cell(homeOthers, tie), arranged)

proc storeSeeds*(memory: OriginalMemory; cup: CompetitionId; seeds: seq[Seed]) =
  ## Name those who do not meet each other.
  let start = cup.placeOf.address
  for i, seed in seeds:
    memory.write(start + seedsAt + uint32(2 * i), int16(seed.team))
    memory.write(start + seedGroupsAt + uint32(i), uint8(seed.group))
  memory.write(start + seedCountAt, uint8(seeds.len))

func readLastFinal*(memory: OriginalMemory; competition: CompetitionId): (ClubId, ClubId) =
  ## The newest line of the history: who was first and second.
  let start = competition.placeOf.address
  (ClubId(memory.read(start + lastWinnerAt, int16)),
   ClubId(memory.read(start + lastSecondAt, int16)))

proc noteLoser*(memory: OriginalMemory; cup: CompetitionId; team: ClubId) =
  ## Remember a team that has lost, if no two others are remembered already.
  for offset in losersAt:
    let place = cup.placeOf.address + offset
    if memory.read(place, int16) == nothing:
      memory.write(place, int16(team))
      return

proc forgetLosers*(memory: OriginalMemory; cup: CompetitionId) =
  for offset in losersAt: memory.write(cup.placeOf.address + offset, nothing)

proc beginKnockout*(memory: OriginalMemory; cup: CompetitionId; round: int; teams: seq[ClubId]) =
  ## Put those who have come through their groups where teams wait to be drawn.
  let start = cup.placeOf.address
  for i, team in teams: memory.write(cup.cell(homeTeams, i), int16(team))
  memory.write(start + teamCountAt, uint8(teams.len))
  memory.write(start + roundAt, int8(round))
