## The match that the original plays: changes to it, and all its memory to be put aside.
## `match_reader.nim` reads it.

import std/options
import io/[layouts, records]
import original_saves/[addresses, match_reader, original_memory]
import sim/[clubs, contests, match_tasks, matches]
export match_reader

const
  pageSize = 0xC5F
  matchPlaces* = @[(address: matchAt, size: matchSize), (levelsAt, 2 * shirtCount * levelSize),
                   (minuteAt, pageSize)] ## all memory about nothing but the match
  playedAt = 0x110810'u32.listed ## the matches of today, as they ended

func numberOf*(task: Task): int =
  ## The original's number of a task. It has room for eight roles in each delivery, but uses only
  ## four.
  const (roleCount, usedRoles, firstOther) = (8, 4, 24)
  let i = ord(task)
  if task < dribblePast: i div usedRoles * roleCount + i mod usedRoles else: i + firstOther

func exchangeSkills(record: Record; skills: var TaskSkills; place: var Option[int]) =
  var placeNumber = if place.isSome: place.get + 1 else: 0
  record.number 0x4, uint8, placeNumber
  place = if placeNumber > 0: some(placeNumber - 1) else: none(int)
  for task, skill in skills.mpairs: record.number 0x5 + 4 * task.numberOf, int32, skill

proc writeMatch*(memory: OriginalMemory; match: Match) =
  ## Store a match that was changed. The clock and how well players play cannot be.
  var changed = match
  openRecord(memory.place(matchAt, matchSize), matchSize, isWriting = true).exchange(changed)
  for side, team in changed.teams.mpairs:
    for number, appearance in team.appearances.mpairs:
      memory.openAppearance(side, number, isWriting = true).exchange(appearance)

proc writeNames*(memory: OriginalMemory; side: MatchSide; shirt: int; first, family: int32) =
  ## Note the numbers of the names of whoever wears a shirt.
  let start = appearancesAt + uint32(appearanceSize * indexOf(side, shirt))
  memory.write(start + firstNameAt, first)
  memory.write(start + familyNameAt, family)

proc writeClock*(memory: OriginalMemory; match: Match) =
  memory.write(minuteAt, int16(match.minute))
  memory.write(halfAt, uint8(ord(match.period) + 1))
  memory.write(injuryTimeAt, int8(match.injuryTime))

proc exchangeSkills*(memory: OriginalMemory; contest: var Contest; isWriting: bool) =
  ## Read or write how good everybody is at his tasks, and if writing also how well he plays.
  for side, team in contest.match.teams.mpairs:
    for number, appearance in team.appearances.mpairs:
      let record = memory.openLevels(side, number, isWriting)
      record.exchangeSkills(contest.skills[side][number], contest.skilledPlaces[side][number])
      if isWriting: record.exchangeLevels(appearance)

proc clearMatch*(memory: OriginalMemory) =
  ## Forget all about the match that was played before.
  for (address, size) in matchPlaces: zeroMem(memory.place(address, size), size)

func matchPlacesSize*(): int =
  result = 0
  for (_, size) in matchPlaces: result += size

func keepPlaces*(memory: OriginalMemory): string =
  ## Remember all about a match, for `bringBackPlaces`.
  result = ""
  for (address, size) in matchPlaces: result.add memory.readBytes(address, size)

proc bringBackPlaces*(memory: OriginalMemory; kept: string) =
  ## Also if there is more behind it.
  var start = 0
  for (address, size) in matchPlaces:
    memory.writeBytes(address, kept[start ..< start + size])
    start += size

proc keepPlayed*(memory: OriginalMemory; place: int) =
  ## Remember the match as it ended, at its place in the list of today.
  memory.writeBytes(playedAt + uint32(place * matchSize), memory.readBytes(matchAt, matchSize))
