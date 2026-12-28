## Let the player choose a team, for the port's pages that need one.

import std/options
import io/meanings
import original_saves/original_memory
import sim/[lists, team_kinds]
import computer, layout, processor, team_choice_bridge

const anything = -1

proc askForTeam*(computer: Computer; kind: var TeamKind): Option[ClubId] =
  ## Show the choice of a team, beginning with this kind; it becomes the kind that was shown last.
  computer.memory.write(textPlace, uint8(ord(kind)))
  let team = computer.call(chooseTeamAt, {eax: int(textPlace), edx: anything, ebx: anything})
  kind = computer.memory.read(textPlace, uint8).meaning(TeamKind)
  if team >= 0: some(ClubId(team)) else: none(ClubId)

proc askForVacantTeam*(computer: Computer; number: int): Option[ClubId] =
  ## Show the teams that a new person can begin at, who is the one with this number.
  computer.memory.write(textPlace, uint8(ord(vacantTeams)))
  let team = computer.call(chooseTeamAt, {eax: int(textPlace), edx: anything, ebx: number})
  if team >= 0: some(ClubId(team)) else: none(ClubId)
