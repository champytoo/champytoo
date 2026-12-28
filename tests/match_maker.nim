## Matches made up for a test: some way in, with whatever may have happened.

import std/random
import host/[live_game, live_match]
import original_saves/[addresses, original_memory]
import sim/games
import sim/matches/matches

const
  minuteAt = 0xA41EBC'u32.listed
  levelsAt = 0x10E972'u32.listed
  levelSize = 0xF5
  lineupSize = 11
  phaseAt = 0x585260'u32.listed + 0x177
  clubSize = 0x5BA

proc makeUpAppearance(random: var Rand; number: int): Appearance =
  let first = if number <= lineupSize: replaced else: onBench
  result.status = random.rand(first .. high(AppearanceStatus))
  if result.status == cameOn: result.minuteOn = random.rand(1 .. 90)

proc makeUpMatch*(memory: OriginalMemory; random: var Rand) =
  ## Turn the match in memory into another one between the same teams.
  var match = memory.readMatch
  memory.write(minuteAt, int16(random.rand(0 .. 100)))
  for side, team in match.teams.mpairs:
    team.importance = random.rand(0 .. 20)
    team.sentOffCount = random.rand(0 .. 2)
    team.substitutions = random.rand(0 .. 3)
    for number, appearance in team.appearances.mpairs:
      appearance = random.makeUpAppearance(number)
      memory.write(levelsAt + uint32(levelSize * (ord(side) * shirtCount + number - 1)),
                   int16(random.rand(0 .. 200)))
  memory.writeMatch(match)

proc setTeam*(memory: OriginalMemory; side: MatchSide; club: ClubId; phase: MatchPhase) =
  ## Let a club be a side of the match in memory, which it has yet to play or not.
  var match = memory.readMatch
  match.teams[side].club = some(club)
  memory.writeMatch(match)
  memory.write(phaseAt + uint32(int(club) * clubSize), uint8(ord(phase)))

proc makeAvailable*(memory: OriginalMemory) =
  ## Let every player play who would be out of today's match.
  for id, player in memory.readGame.players:
    var changed = player
    changed.isUnavailable = false
    memory.writePlayer(id, changed)
