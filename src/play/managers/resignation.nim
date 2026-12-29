## Let a person give up the job at a team.

import std/options
import ../../ui/[board_comments, display, languages, names]
import ../../world/[jobs, worlds]
import ../menus/menus

func tellResignation(team: ClubId; club: Club; manager: Manager): Message =
  let name = manager.fullName
  Message(team: team, title: tr("{manager} Resigns", manager = name),
          text: tr("{manager} has resigned as manager of {team}.", manager = name,
                   team = club.englishLongName) & " " &
                tr("{team} are now looking for a new manager.", team = club.englishShortName))

proc resign*(menus: Menus; team: ClubId; isRetiring = false) =
  ## Let the manager of a team leave it. Unless they retire, they are asked whether they mean it.
  template game: untyped = menus.game
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  if isRetiring or menus.display.confirm(Message(team: team, title: manager.fullName,
      text: tr("Resign from your position as manager of {team} ?", team = club.englishLongName))):
    menus.display.tell(if isRetiring: game.tellRetirement(team)
                       else: tellResignation(team, club, manager))
    menus.world.resign(team)
