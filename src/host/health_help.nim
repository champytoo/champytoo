## What the rules about the health of players ask the original.

import std/[options, tables]
import ../sim/[games, gatherings, reports, squad_changes]
import computer, fixture_list, live_game, national_squads_bridge

type
  Matches* = ref object
    ## The days until the next match of each team, as it is asked for again and again.
    days: Table[ClubId, Option[int]]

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
  var team = computer.memory.readClub(nation)
  if takesShirt:
    team.takeOffShirt(id)
    team.leaveSquad(id)
  inc team.missing
  computer.memory.writeClub(nation, team)
