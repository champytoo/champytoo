## All that the port does itself while the original does the rest.

import computer, fixes, page_display, search_bridge, squad_bridge, tactics_bridge,
    team_choice_bridge, transfers_bridge

proc showOwnPages*(computer: Computer; keptBugs: set[Bug]) =
  ## Show the port's pages instead of the original's from now on, but with the bugs to be kept.
  let display = computer.newHostDisplay
  computer.showTeamChoice(display)
  computer.showSquads(display)
  computer.showTactics(display)
  computer.showTransfers(display, keepsWrongYear = wrongTransferYear in keptBugs)
  computer.showSearches(display, keepsWrongAges = wrongSearchAges in keptBugs)
