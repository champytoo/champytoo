## The match that is played, read out of the original's memory, and changes to it written back.

import ../io/[layouts, records]
import ../sim/[clubs, matches]
import guest_memory, layout

const
  matchAt = 0xA42B1C'u32.listed
  matchSize = 0x887
  appearancesAt = 0xA42B5D'u32.listed ## of the home side; the away side's follow
  appearanceSize = 0x33
  # What the original keeps elsewhere for each shirt: how well its wearer plays now.
  levelsAt = 0x10E972'u32.listed
  levelSize = 0xF5
  minuteAt = 0xA41EBC'u32.listed
  halfAt = 0xA41EBE'u32.listed

type KeptMatch* = distinct string ## the match as it was

func indexOf(side: MatchSide; number: int): int = ord(side) * shirtCount + number - 1

func openAppearance(memory: GuestMemory; side: MatchSide; number: int; isWriting: bool): Record =
  let start = appearancesAt + uint32(appearanceSize * indexOf(side, number))
  openRecord(memory.place(start, appearanceSize), appearanceSize, isWriting)

func readMatch*(memory: GuestMemory): Match =
  ## The match as it is now.
  openRecord(memory.place(matchAt, matchSize), matchSize, isWriting = false).exchange(result)
  for side, team in result.teams.mpairs:
    for number, appearance in team.appearances.mpairs:
      memory.openAppearance(side, number, isWriting = false).exchange(appearance)
      appearance.level = memory.read(levelsAt + uint32(levelSize * indexOf(side, number)), int16)
  result.minute = memory.read(minuteAt, int16)
  result.half = int(memory.read(halfAt, uint8))

proc writeMatch*(memory: GuestMemory; match: Match) =
  ## Store a match that was changed. The clock and how well players play cannot be.
  var changed = match
  openRecord(memory.place(matchAt, matchSize), matchSize, isWriting = true).exchange(changed)
  for side, team in changed.teams.mpairs:
    for number, appearance in team.appearances.mpairs:
      memory.openAppearance(side, number, isWriting = true).exchange(appearance)

func keepMatch*(memory: GuestMemory): KeptMatch =
  ## Remember the match as it is, for `bringBack`.
  KeptMatch(memory.readBytes(matchAt, matchSize))

proc bringBack*(memory: GuestMemory; match: KeptMatch) = memory.writeBytes(matchAt, string(match))
