## What people decide on the pages of players and teams, for whoever opens these pages.

import doors, other_player, own_call_up, own_people, own_player, own_vacancies, scouting, search,
    transfer_office

proc connect*(doors: Doors; people: OwnPeople) =
  ## Let the doors lead to it.
  let (office, display) = (people.newTransferOffice, people.display)
  let house {.cursor.} = doors # which owns what follows, not the other way around
  doors.decideAboutOwn = proc (player: PlayerId) =
    house.whileDealing: display.decideAboutPlayer(office, player)
  doors.decideAboutOther = proc (player: PlayerId; team: ClubId) =
    house.whileDealing: display.decideAboutOther(office, player, team)
  doors.callUp = proc (player: PlayerId) = people.letPersonCallUp(player)
  doors.applyForJob = proc (person: ManagerId; team: ClubId) = people.letPersonApply(person, team)

proc connect*(doors: Doors; people: OwnPeople; last: LastSearch; keepsWrongAges = false) =
  ## Let the door lead to the search. Whoever is found there is wanted by the team that looks.
  doors.openSearch = proc (team: ClubId; isShortlist: bool) =
    let world = people.world
    world.game.offeredClub = some(team)
    people.display.searchPlayers(Scouting(people: people, last: last, team: team), isShortlist,
                                 keepsWrongAges)
    world.game.offeredClub = none(ClubId)
