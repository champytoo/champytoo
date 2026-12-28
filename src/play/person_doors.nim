## What people decide on the pages of players and teams, for whoever opens these pages.

import countries/call_up
import days/everybody
import managers/vacancies
import transfers/[other_player, own_player, scouting, search, trade]
import doors

proc connect*(doors: Doors; people: People) =
  ## Let the doors lead to it.
  let (trade, display) = (people.newTrade, people.display)
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.decideAboutOwn = proc (player: PlayerId) =
    house.whileDealing: display.decideAboutPlayer(trade, player)
  doors.decideAboutOther = proc (player: PlayerId; team: ClubId) =
    house.whileDealing: display.decideAboutOther(trade, player, team)
  doors.callUp = proc (player: PlayerId) = people.letPersonCallUp(player)
  doors.applyForJob = proc (person: ManagerId; team: ClubId) = people.letPersonApply(person, team)

proc connect*(doors: Doors; people: People; last: LastSearch; keepsWrongAges = false) =
  ## Let the door lead to the search. Whoever is found there is wanted by the team that looks.
  doors.openSearch = proc (team: ClubId; isShortlist: bool) =
    let world = people.world
    world.game.offeredClub = some(team)
    people.display.searchPlayers(Scouting(people: people, last: last, team: team), isShortlist,
                                 keepsWrongAges)
    world.game.offeredClub = none(ClubId)
