## What people decide on the pages of players and teams, for whoever opens these pages.

import ../mode/[other_player, own_player]
import doors, own_associations, own_people, own_transfer_office,
    own_vacancies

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
