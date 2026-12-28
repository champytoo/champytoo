## The match that is in the original's memory: one that is played, or a report of one before.

import std/options
import ../io/[competition_layouts, layouts, meanings, records]
import ../sim/clubs
import ../sim/matches/[contests, matches]
import addresses, original_memory

const
  matchAt* = 0xA42B1C'u32.listed
  matchSize* = 0x887
  appearancesAt* = 0xA42B5B'u32.listed ## of the home side; the away side's follow
  appearanceSize* = 0x33
  firstNameAt* = 0x2
  familyNameAt* = 0x6
  # What the original keeps elsewhere for each shirt: how well its wearer can play now.
  levelsAt* = 0x10E970'u32.listed
  levelSize* = 0xF5
  minuteAt* = 0xA41EBC'u32.listed ## first among what the page of the match has too
  halfAt* = 0xA41EBE'u32.listed
  injuryTimeAt* = 0xA41EBF'u32.listed
  roundsAt = 0x17337E'u32.listed
  roundSize = 7
  competitionSize = 0x7D4

type KeptMatch* = distinct string ## the match as it was

func indexOf*(side: MatchSide; number: int): int = ord(side) * shirtCount + number - 1

func openAppearance*(memory: OriginalMemory; side: MatchSide; number: int;
                     isWriting: bool): Record =
  let start = appearancesAt + uint32(appearanceSize * indexOf(side, number))
  openRecord(memory.place(start, appearanceSize), appearanceSize, isWriting)

func openLevels*(memory: OriginalMemory; side: MatchSide; number: int; isWriting: bool): Record =
  let start = levelsAt + uint32(levelSize * indexOf(side, number))
  openRecord(memory.place(start, levelSize), levelSize, isWriting)

func exchangeLevels*(record: Record; appearance: var Appearance) =
  record.number 0x0, int16, appearance.ownLevel
  record.number 0x2, int16, appearance.level

func readMatch*(memory: OriginalMemory): Match =
  ## The match as it is now.
  openRecord(memory.place(matchAt, matchSize), matchSize, isWriting = false).exchange(result)
  for side, team in result.teams.mpairs:
    for number, appearance in team.appearances.mpairs:
      memory.openAppearance(side, number, isWriting = false).exchange(appearance)
      memory.openLevels(side, number, isWriting = false).exchangeLevels(appearance)
  if result.competition.isSome:
    let start = roundsAt + uint32(int(result.competition.get) * competitionSize +
                                  result.round * roundSize)
    openRecord(memory.place(start, roundSize), roundSize, isWriting = false).exchange(result.rules)
  result.minute = memory.read(minuteAt, int16)
  result.period = max(0, int(memory.read(halfAt, uint8)) - 1).meaning(Period)
  result.injuryTime = memory.read(injuryTimeAt, int8)

func readNameNumbers*(memory: OriginalMemory; side: MatchSide;
                      shirt: int): tuple[first, family: int32] =
  ## The numbers of the names of whoever wore a shirt.
  let start = appearancesAt + uint32(appearanceSize * indexOf(side, shirt))
  (memory.read(start + firstNameAt, int32), memory.read(start + familyNameAt, int32))

func keepMatch*(memory: OriginalMemory): KeptMatch =
  ## Remember the match as it is, for `bringBack`.
  KeptMatch(memory.readBytes(matchAt, matchSize))

proc bringBack*(memory: OriginalMemory; match: KeptMatch) =
  memory.writeBytes(matchAt, string(match))
