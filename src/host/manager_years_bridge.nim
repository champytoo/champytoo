## The end of a season for the managers, in the middle of the original's routine for it: who
## retires, and who comes for him.

import std/options
import ../sim/[first_day, games, manager_years]
import ../ui/season_news
import board_comments_bridge, boards_bridge, computer, layout, live_game,
    live_people, live_random, page_display, processor, stand_ins, successors_bridge

const
  managersAt = 0x47E55'u32
  nextManagerAt = 0x47FD1'u32 ## with the number of the next one in `ebx`
  clubsAt = 0x47FE5'u32 ## where it goes on when all are done
  showProgressAt = 0x184E4'u32

proc retire(people: LivePeople; id: ManagerId) =
  ## Let somebody else have the place of a manager, and tell everybody if a club has lost him.
  let computer = people.computer
  let club = people.market.game.managers[id].club
  people.storeRandom
  if club.isSome:
    computer.call(retirementAt, {eax: int(club.get)})
    computer.call(dismissAt, {eax: int(club.get)})
  computer.call(replaceManagerAt, {eax: int(id)})
  people.refresh
  people.market.game.completeManager(id, people.random)

proc endSeason(people: LivePeople; id: ManagerId) =
  ## All that the end of a season does to a manager.
  template manager: untyped = people.market.game.managers[id]
  manager.updateReputation
  if manager.decidesToRetire(people.market.game.seasonsBegun, people.random):
    people.store(id)
    people.retire(id)
  inc manager.yearsInGame
  people.store(id)
  people.storeRandom

proc endSeasons(people: LivePeople; first: int) =
  let computer = people.computer
  people.refresh
  let before = computer.processor.readRegisters
  let count = people.market.game.managers.len
  for number in first ..< count:
    computer.processor.writeRegisters(before)
    computer.continueAt(nextManagerAt, ebx, number)
    computer.remember([randomPlace, ManagerId(number).placeOf])
    people.endSeason(ManagerId(number))
    computer.call(showProgressAt, {eax: number, edx: count})
  computer.processor.writeRegisters(before)
  computer.processor[eip] = clubsAt.listed

proc retireManagers*(computer: Computer) =
  ## Take over from now on.
  let people = computer.newLivePeople
  computer.takeOverAt(managersAt, proc () =
    people.refresh
    computer.showBusy(describeSeasonEnd(people.market.game.season, "Updating Managers"))
    people.endSeasons(first = 0))
  computer.takeOverAt(nextManagerAt, proc () =
    people.endSeasons(first = int(computer.processor[ebx] and 0xFFFF)))
