## Which teams persons lead, in the memory of the original.

import std/options
import original_saves/[game_reader, original_memory]
import sim/games

const managerAt = 0x25'u32 ## of a club

func isLedByPerson*(memory: OriginalMemory; team: ClubId; orOnHoliday = false): bool =
  ## Does somebody lead a team who is not on holiday, or who may be?
  let number = memory.read(team.placeOf.address + managerAt, int16)
  if number < 0: return false
  var (manager, person) = (Manager(), Human())
  memory.refresh(ManagerId(number), manager)
  if manager.human.isNone: return false
  memory.refresh(manager.human.get, person)
  orOnHoliday or not person.isOnHoliday

func listLedTeams*(memory: OriginalMemory; orOnHoliday = false): seq[ClubId] =
  ## The clubs and national teams that persons lead, without those of people on holiday, or with
  ## them.
  if memory.count(humanTable) == 0: return
  result = @[]
  for number in 0 ..< memory.count(clubTable):
    if memory.isLedByPerson(ClubId(number), orOnHoliday): result.add ClubId(number)
