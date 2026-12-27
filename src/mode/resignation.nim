## Let a person give up the job at a team.

import std/[options, strutils]
import ../sim/games
import ../ui/[display, names]
import front_office

proc announce(display: Display; club: Club; team: ClubId; manager: Manager; isRetiring: bool) =
  ## What the papers say.
  let name = manager.fullName
  let (long, short) = (club.englishLongName, club.englishShortName)
  display.tell(if isRetiring:
    Message(team: team, title: manager.secondName & " Retires",
            text: ("$1 has resigned from his job as $2 manager, and retired from football. " &
              "$3 are now looking for a new manager.") % [name, long, short])
  else:
    Message(team: team, title: name & " Resigns",
            text: "$1 has resigned as manager of $2. $3 are now looking for a new manager." %
              [name, long, short]))

proc resign*(office: FrontOffice; game: Game; team: ClubId; isRetiring = false) =
  ## Let the manager of a team leave it. Unless they retire, they are asked whether they mean it.
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  if isRetiring or office.display.confirm(Message(team: team, title: manager.fullName,
      text: "Resign from your position as manager of " & club.englishLongName & " ?")):
    office.display.announce(club, team, manager, isRetiring)
    office.releaseManager(team)
