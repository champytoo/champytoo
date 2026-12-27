## All that the port does itself while the original does the rest.

import computer, page_display, squad_bridge, tactics_bridge, team_choice_bridge

proc showOwnPages*(computer: Computer) =
  ## Show the port's pages instead of the original's from now on.
  let display = computer.newHostDisplay
  computer.showTeamChoice(display)
  computer.showSquads(display)
  computer.showTactics(display)
