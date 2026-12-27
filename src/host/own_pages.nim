## All that the port does itself while the original does the rest.

import computer, page_display, selection_bridge, team_choice_bridge

proc showOwnPages*(computer: Computer) =
  ## Show the port's pages instead of the original's from now on, and follow the port's rules.
  let display = computer.newHostDisplay
  computer.showTeamChoice(display)
  computer.showSquads(display)
  computer.showTactics(display)
  computer.showTransfers(display, keepsWrongYear = wrongTransferYear in keptBugs)
  computer.showSearches(display, keepsWrongAges = wrongSearchAges in keptBugs)
  computer.chooseTeams
