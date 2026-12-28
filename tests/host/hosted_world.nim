## All of the game that the original has in progress, to compare it with one of the port's.

import original_saves/[stored_games, world_reader]
import sim/contests
import world/worlds
import computer, disk, live_facts, live_match, slot_storage

proc readWorld*(computer: Computer): World =
  ## The game as it is now.
  let memory = computer.memory
  var histories: Histories
  for file, contents in histories.mpairs:
    contents = computer.disk.readWritten(file.nameIn(memory.readSlot))
  memory.readWorld(histories)

proc readCurrentMatch*(computer: Computer): CurrentMatch =
  ## The match that is played now.
  var contest: Contest
  contest.match = computer.memory.readMatch
  computer.memory.exchangeSkills(contest, isWriting = false)
  CurrentMatch(match: contest.match, skills: contest.skills, skilledPlaces: contest.skilledPlaces)
