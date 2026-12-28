## Let a person give up the job at a team.

import std/[options, strutils]
import ../ui/[board_comments, display, names]
import ../world/[jobs, worlds]
import front_office

func tellResignation(team: ClubId; club: Club; manager: Manager): Message =
  let name = manager.fullName
  Message(team: team, title: name & " Resigns",
          text: "$1 has resigned as manager of $2. $3 are now looking for a new manager." %
            [name, club.englishLongName, club.englishShortName])

proc resign*(office: FrontOffice; team: ClubId; isRetiring = false) =
  ## Let the manager of a team leave it. Unless they retire, they are asked whether they mean it.
  template game: untyped = office.game
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  if isRetiring or office.display.confirm(Message(team: team, title: manager.fullName,
      text: "Resign from your position as manager of " & club.englishLongName & " ?")):
    office.display.tell(if isRetiring: game.tellRetirement(team)
                        else: tellResignation(team, club, manager))
    office.world.resign(team)
