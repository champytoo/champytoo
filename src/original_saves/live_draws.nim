## The draws of cups in the original's memory. Leagues have one too, for the order of their teams.

import std/options
import ../sim/[competition_past, cup_draws, entered_competitions, games]
import guest_memory, layout, live_game

type DrawColumn = enum
  ## What is kept of a pair in a draw, or of a team that waits to be drawn.
  homeTeams, homeOthers, awayTeams, awayOthers

const
  columns: array[DrawColumn, uint32] = [0x20B'u32, 0x2FB, 0x3EB, 0x4DB]
  (seedCountAt, enteredAt, roundAt, teamCountAt, lastMatchAt) =
    (0x1CA'u32, 0x149'u32, 0x5CF'u32, 0x5D0'u32, 0x5D1'u32)
  (seedsAt, seedGroupsAt) = (0x14A'u32, 0x1CB'u32)
  losersAt = [0x5CB'u32, 0x5CD] ## of the semi-finals
  (lastWinnerAt, lastSecondAt) = (0x5D7'u32, 0x5D9'u32)
  (nothing, arranged) = (-1'i16, -2'i16)

proc clearDraw*(memory: GuestMemory; competition: CompetitionId) =
  ## Let a competition begin anew.
  for offset in [seedCountAt, enteredAt, roundAt, teamCountAt, lastMatchAt]:
    memory.write(competition.placeOf.address + offset, 0'u8)

proc enterDraw*(memory: GuestMemory; competition: CompetitionId; teams: seq[ClubId]) =
  ## Put teams behind those that wait to be drawn.
  let start = competition.placeOf.address
  for team in teams:
    let count = memory.read(start + teamCountAt, uint8)
    for column in DrawColumn:
      memory.write(start + columns[column] + 2 * uint32(count),
                   if column == homeTeams: int16(team) else: nothing)
    memory.write(start + teamCountAt, count + 1)
    memory.write(start + enteredAt, memory.read(start + enteredAt, uint8) + 1)

func countTeams(memory: GuestMemory; cup: CompetitionId): int =
  int(memory.read(cup.placeOf.address + teamCountAt, int8))

proc endDraws*(memory: GuestMemory; cup: CompetitionId) =
  memory.write(cup.placeOf.address + teamCountAt, 0'u8)

proc beginRound*(memory: GuestMemory; cup: CompetitionId; round: int) =
  let start = cup.placeOf.address
  memory.write(start + teamCountAt, int8(memory.countTeams(cup) div 2))
  memory.write(start + roundAt, int8(round))

func cell(cup: CompetitionId; column: DrawColumn; line: int): Address =
  cup.placeOf.address + columns[column] + uint32(2 * line)

func readTie(memory: GuestMemory; cup: CompetitionId; line: int): Tie =
  func read(column: DrawColumn): Option[ClubId] =
    let number = memory.read(cup.cell(column, line), int16)
    if number >= 0: some(ClubId(number)) else: none(ClubId)
  Tie(home: Contender(team: read(homeTeams), other: read(homeOthers)),
      away: Contender(team: read(awayTeams), other: read(awayOthers)),
      isArranged: arranged in [memory.read(cup.cell(homeOthers, line), int16),
                               memory.read(cup.cell(awayOthers, line), int16)])

func readTies*(memory: GuestMemory; cup: CompetitionId): seq[Tie] =
  result = @[]
  for line in 0 ..< memory.countTeams(cup) div 2: result.add memory.readTie(cup, line)

func readDraw*(memory: GuestMemory; cup: CompetitionId): seq[Tie] =
  ## A line for each team that is in the draw.
  result = @[]
  for line in 0 ..< memory.countTeams(cup): result.add memory.readTie(cup, line)

func isInRound*(memory: GuestMemory; team: ClubId; cup: CompetitionId): bool =
  ## Is a team in the current round of a cup?
  var competition: Competition
  memory.refresh(cup, competition)
  memory.readDraw(cup).hasInRound(competition, team)

func countEntered*(memory: GuestMemory; cup: CompetitionId): int =
  int(memory.read(cup.placeOf.address + enteredAt, uint8))

func readContenders*(memory: GuestMemory; cup: CompetitionId): seq[Contender] =
  ## Each is where the tie was that it comes from.
  result = @[]
  for line in 0 ..< memory.countTeams(cup): result.add memory.readTie(cup, line).keepDrawn

proc putFirst*(memory: GuestMemory; cup: CompetitionId; winner, loser: ClubId; count: int) =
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

proc storeTies*(memory: GuestMemory; cup: CompetitionId; ties: seq[Tie]) =
  ## Keep who meets whom. The mark of a match that is arranged stays where it is.
  for line, tie in ties:
    let teams: array[DrawColumn, Option[ClubId]] =
      [tie.home.team, tie.home.other, tie.away.team, tie.away.other]
    for column, team in teams:
      let place = cup.cell(column, line)
      if tie.isArranged and memory.read(place, int16) == arranged: continue
      memory.write(place, if team.isSome: int16(team.get) else: nothing)

proc noteArranged*(memory: GuestMemory; cup: CompetitionId; tie: int) =
  memory.write(cup.cell(homeOthers, tie), arranged)

proc storeSeeds*(memory: GuestMemory; cup: CompetitionId; seeds: seq[Seed]) =
  ## Name those who do not meet each other.
  let start = cup.placeOf.address
  for i, seed in seeds:
    memory.write(start + seedsAt + uint32(2 * i), int16(seed.team))
    memory.write(start + seedGroupsAt + uint32(i), uint8(seed.group))
  memory.write(start + seedCountAt, uint8(seeds.len))

func readSeeds*(memory: GuestMemory; cup: CompetitionId): seq[Seed] =
  let start = cup.placeOf.address
  result = @[]
  for i in 0 ..< int(memory.read(start + seedCountAt, int8)):
    result.add Seed(team: ClubId(memory.read(start + seedsAt + uint32(2 * i), int16)),
                    group: int(memory.read(start + seedGroupsAt + uint32(i), int8)))

func readKnownSeeds*(memory: GuestMemory; cup: CompetitionId): seq[Seed] =
  ## None if the first two are the same team: then nobody has chosen them yet.
  result = memory.readSeeds(cup)
  if result.len > 1 and result[0].team == result[1].team: result.setLen(0)

func readLastFinal*(memory: GuestMemory; competition: CompetitionId): (ClubId, ClubId) =
  ## The newest line of the history: who was first and second.
  let start = competition.placeOf.address
  (ClubId(memory.read(start + lastWinnerAt, int16)),
   ClubId(memory.read(start + lastSecondAt, int16)))

proc noteLoser*(memory: GuestMemory; cup: CompetitionId; team: ClubId) =
  ## Remember a team that has lost, if no two others are remembered already.
  for offset in losersAt:
    let place = cup.placeOf.address + offset
    if memory.read(place, int16) == nothing:
      memory.write(place, int16(team))
      return

func readLosers*(memory: GuestMemory; cup: CompetitionId): array[2, ClubId] =
  result = default(array[2, ClubId])
  for i, offset in losersAt:
    result[i] = ClubId(memory.read(cup.placeOf.address + offset, int16))

proc forgetLosers*(memory: GuestMemory; cup: CompetitionId) =
  for offset in losersAt: memory.write(cup.placeOf.address + offset, nothing)

proc beginKnockout*(memory: GuestMemory; cup: CompetitionId; round: int; teams: seq[ClubId]) =
  ## Put those who have come through their groups where teams wait to be drawn.
  let start = cup.placeOf.address
  for i, team in teams: memory.write(cup.cell(homeTeams, i), int16(team))
  memory.write(start + teamCountAt, uint8(teams.len))
  memory.write(start + roundAt, int8(round))
