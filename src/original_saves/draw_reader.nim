## The draws of cups in the original's memory. Leagues have one too, for the order of their teams.

import std/options
import ../sim/games
import ../sim/competitions/[competition_past, cup_draws]
import addresses, game_reader, original_memory

type DrawColumn* = enum
  ## What is kept of a pair in a draw, or of a team that waits to be drawn.
  homeTeams, homeOthers, awayTeams, awayOthers

const
  columns*: array[DrawColumn, uint32] = [0x20B'u32, 0x2FB, 0x3EB, 0x4DB]
  (seedCountAt*, enteredAt*, teamCountAt*) = (0x1CA'u32, 0x149'u32, 0x5D0'u32)
  (seedsAt*, seedGroupsAt*) = (0x14A'u32, 0x1CB'u32)
  losersAt* = [0x5CB'u32, 0x5CD] ## of the semi-finals
  arranged* = -2'i16

func countTeams*(memory: OriginalMemory; cup: CompetitionId): int =
  int(memory.read(cup.placeOf.address + teamCountAt, int8))

func cell*(cup: CompetitionId; column: DrawColumn; line: int): Address =
  cup.placeOf.address + columns[column] + uint32(2 * line)

func readTie*(memory: OriginalMemory; cup: CompetitionId; line: int): Tie =
  func read(column: DrawColumn): Option[ClubId] =
    let number = memory.read(cup.cell(column, line), int16)
    if number >= 0: some(ClubId(number)) else: none(ClubId)
  Tie(home: Contender(team: read(homeTeams), other: read(homeOthers)),
      away: Contender(team: read(awayTeams), other: read(awayOthers)),
      isArranged: arranged in [memory.read(cup.cell(homeOthers, line), int16),
                               memory.read(cup.cell(awayOthers, line), int16)])

func readDraw*(memory: OriginalMemory; cup: CompetitionId): seq[Tie] =
  ## A line for each team that is in the draw.
  result = @[]
  for line in 0 ..< memory.countTeams(cup): result.add memory.readTie(cup, line)

func countEntered*(memory: OriginalMemory; cup: CompetitionId): int =
  int(memory.read(cup.placeOf.address + enteredAt, uint8))

func readSeeds*(memory: OriginalMemory; cup: CompetitionId): seq[Seed] =
  let start = cup.placeOf.address
  result = @[]
  for i in 0 ..< int(memory.read(start + seedCountAt, int8)):
    result.add Seed(team: ClubId(memory.read(start + seedsAt + uint32(2 * i), int16)),
                    group: int(memory.read(start + seedGroupsAt + uint32(i), int8)))

func readKnownSeeds*(memory: OriginalMemory; cup: CompetitionId): seq[Seed] =
  ## None if the first two are the same team: then nobody has chosen them yet.
  result = memory.readSeeds(cup)
  if result.len > 1 and result[0].team == result[1].team: result.setLen(0)

func readLosers*(memory: OriginalMemory; cup: CompetitionId): array[2, ClubId] =
  result = default(array[2, ClubId])
  for i, offset in losersAt:
    result[i] = ClubId(memory.read(cup.placeOf.address + offset, int16))
