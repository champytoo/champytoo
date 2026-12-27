## All that the port does itself while the original does the rest.

import computer, deals_bridge, fixes, new_names_bridge, page_display, search_bridge,
    selection_bridge, squad_bridge, tactics_bridge, team_choice_bridge, transfers_bridge

proc standInForAll*(computer: Computer; keptBugs: set[Bug]) =
  ## Show the port's pages instead of the original's from now on, but with the bugs to be kept, and
  ## follow the port's rules.
  let display = computer.newHostDisplay
  computer.showTeamChoice(display)
  computer.showSquads(display)
  computer.showTactics(display)
  computer.showTransfers(display, keepsWrongYear = wrongTransferYear in keptBugs)
  computer.showSearches(display, keepsWrongAges = wrongSearchAges in keptBugs)
  computer.showDeals(display, keptBugs)
  computer.chooseTeams
  computer.listNewNames
