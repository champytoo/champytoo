## The match that the original plays: changes to it, and how good everybody is at his tasks.
## `fixture_reader.nim` reads the rest.

import std/options
import io/[layouts, records]
import original_saves/[fixture_reader, original_memory]
import sim/matches/[contests, match_tasks, matches]

export fixture_reader

func numberOf(task: Task): int =
  ## The original's number of a task. It has room for eight roles in each delivery, but uses only
  ## four.
  const (roleCount, usedRoles, firstOther) = (8, 4, 24)
  let i = ord(task)
  if task < dribblePast: i div usedRoles * roleCount + i mod usedRoles else: i + firstOther

func readSkills(record: Record; skills: var TaskSkills; place: var Option[int]) =
  var placeNumber = 0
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

func readSkills*(memory: OriginalMemory; contest: var Contest) =
  ## Read how good everybody is at his tasks.
  for side, team in contest.match.teams:
    for number in team.appearances.low .. team.appearances.high:
      memory.openLevels(side, number, isWriting = false).readSkills(
        contest.skills[side][number], contest.skilledPlaces[side][number])
