## The match that is played, read out of the original's memory, and changes to it written back.

import std/options
import ../io/[competition_layouts, layouts, records]
import ../sim/[clubs, contests, match_tasks, matches]
import guest_memory, layout

const
  matchAt = 0xA42B1C'u32.listed
  matchSize = 0x887
  appearancesAt = 0xA42B5B'u32.listed ## of the home side; the away side's follow
  appearanceSize = 0x33
  firstNameAt = 0x2
  familyNameAt = 0x6
  # What the original keeps elsewhere for each shirt: how well its wearer can play now.
  levelsAt = 0x10E970'u32.listed
  levelSize = 0xF5
  minuteAt = 0xA41EBC'u32.listed ## first among what the page of the match has too
  pageSize = 0xC5F
  halfAt = 0xA41EBE'u32.listed
  injuryTimeAt = 0xA41EBF'u32.listed
  roundsAt = 0x17337E'u32.listed
  roundSize = 7
  competitionSize = 0x7D4

  matchPlaces* = @[(address: matchAt, size: matchSize), (levelsAt, 2 * shirtCount * levelSize),
                   (minuteAt, pageSize)] ## all memory about nothing but the match

  playedAt = 0x110810'u32.listed ## the matches of today, as they ended

type KeptMatch* = distinct string ## the match as it was

func indexOf(side: MatchSide; number: int): int = ord(side) * shirtCount + number - 1

func openAppearance(memory: GuestMemory; side: MatchSide; number: int; isWriting: bool): Record =
  let start = appearancesAt + uint32(appearanceSize * indexOf(side, number))
  openRecord(memory.place(start, appearanceSize), appearanceSize, isWriting)

func openLevels(memory: GuestMemory; side: MatchSide; number: int; isWriting: bool): Record =
  let start = levelsAt + uint32(levelSize * indexOf(side, number))
  openRecord(memory.place(start, levelSize), levelSize, isWriting)

func exchangeLevels(record: Record; appearance: var Appearance) =
  record.number 0x0, int16, appearance.ownLevel
  record.number 0x2, int16, appearance.level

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

func readMatch*(memory: GuestMemory): Match =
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
  result.period = Period(max(0, int(memory.read(halfAt, uint8)) - 1))
  result.injuryTime = memory.read(injuryTimeAt, int8)

proc writeMatch*(memory: GuestMemory; match: Match) =
  ## Store a match that was changed. The clock and how well players play cannot be.
  var changed = match
  openRecord(memory.place(matchAt, matchSize), matchSize, isWriting = true).exchange(changed)
  for side, team in changed.teams.mpairs:
    for number, appearance in team.appearances.mpairs:
      memory.openAppearance(side, number, isWriting = true).exchange(appearance)

proc writeDayLevels*(memory: GuestMemory; side: MatchSide; team: MatchTeam) =
  ## Store how well everybody in a team can play today.
  for number, appearance in team.appearances:
    var level = appearance.ownLevel
    memory.openLevels(side, number, isWriting = true).number(0x0, int16, level)

func readNameNumbers*(memory: GuestMemory; side: MatchSide;
                      shirt: int): tuple[first, family: int32] =
  ## The numbers of the names of whoever wore a shirt.
  let start = appearancesAt + uint32(appearanceSize * indexOf(side, shirt))
  (memory.read(start + firstNameAt, int32), memory.read(start + familyNameAt, int32))

proc writeNames*(memory: GuestMemory; side: MatchSide; shirt: int; first, family: int32) =
  ## Note the numbers of the names of whoever wears a shirt.
  let start = appearancesAt + uint32(appearanceSize * indexOf(side, shirt))
  memory.write(start + firstNameAt, first)
  memory.write(start + familyNameAt, family)

proc writeClock*(memory: GuestMemory; match: Match) =
  memory.write(minuteAt, int16(match.minute))
  memory.write(halfAt, uint8(ord(match.period) + 1))
  memory.write(injuryTimeAt, int8(match.injuryTime))

proc exchangeSkills*(memory: GuestMemory; contest: var Contest; isWriting: bool) =
  ## Read or write how good everybody is at his tasks, and if writing also how well he plays.
  for side, team in contest.match.teams.mpairs:
    for number, appearance in team.appearances.mpairs:
      let record = memory.openLevels(side, number, isWriting)
      record.exchangeSkills(contest.skills[side][number], contest.skilledPlaces[side][number])
      if isWriting: record.exchangeLevels(appearance)

func keepMatch*(memory: GuestMemory): KeptMatch =
  ## Remember the match as it is, for `bringBack`.
  KeptMatch(memory.readBytes(matchAt, matchSize))

proc bringBack*(memory: GuestMemory; match: KeptMatch) = memory.writeBytes(matchAt, string(match))

proc clearMatch*(memory: GuestMemory) =
  ## Forget all about the match that was played before.
  for (address, size) in matchPlaces: zeroMem(memory.place(address, size), size)

func matchPlacesSize*(): int =
  result = 0
  for (_, size) in matchPlaces: result += size

func keepPlaces*(memory: GuestMemory): string =
  ## Remember all about a match, for `bringBackPlaces`.
  result = ""
  for (address, size) in matchPlaces: result.add memory.readBytes(address, size)

proc bringBackPlaces*(memory: GuestMemory; kept: string) =
  ## Also if there is more behind it.
  var start = 0
  for (address, size) in matchPlaces:
    memory.writeBytes(address, kept[start ..< start + size])
    start += size

proc keepPlayed*(memory: GuestMemory; place: int) =
  ## Remember the match as it ended, at its place in the list of today.
  memory.writeBytes(playedAt + uint32(place * matchSize), memory.readBytes(matchAt, matchSize))
