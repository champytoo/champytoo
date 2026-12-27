## What the rules about the health of players ask the original.

import std/[options, tables]
import ../sim/[games, gatherings, reports]
import computer, fixture_list, guest_memory, layout, live_game, national_squads_bridge,
    processor

type
  Matches* = ref object
    ## The days until the next match of each team, as it is asked for again and again.
    days: Table[ClubId, Option[int]]

const
  (findShirt, takeShirt, leaveSquad) = (0x72834'u32, 0x72814'u32, 0x7AE80'u32)
  sentHomeAt = 0x121 ## of a nation: how many are to be called up in the place of others

proc forget*(matches: Matches) = matches.days.clear

proc countDays*(matches: Matches; computer: Computer; team: ClubId; today: Date): Option[int] =
  ## The days until the next match of a team.
  matches.days.withValue(team, days): return days[]
  result = computer.countDaysToMatch(team, today)
  matches.days[team] = result

proc findDuty*(associations: Associations; nation: ClubId): Option[Duty] =
  ## The matches that a national team has to play soon.
  associations.readCompetitions
  let gathering = associations.findGathering(nation)
  if gathering.task > replaceMissing: return none(Duty)
  some(Duty(matches: associations.describe(gathering, nation),
            canReplace: gathering.task == replaceMissing))

proc sendHome*(computer: Computer; id: PlayerId; nation: ClubId; takesShirt: bool) =
  ## Take somebody out of his national team, which needs another one then.
  let memory = computer.memory
  if takesShirt:
    let shirt = computer.call(findShirt, {eax: int(id), edx: int(nation)})
    computer.call(takeShirt, {eax: int(nation), edx: int(cast[int8](shirt and 0xFF))})
    computer.call(leaveSquad, {eax: int(id), edx: int(nation)})
  let place = clubTable.start.listed + Address(int(nation) * clubTable.size + sentHomeAt)
  memory.write(place, memory.read(place, uint8) + 1)
