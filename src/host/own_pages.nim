## All that the port does itself while the original does the rest.

import computer, fixtures_bridge, new_names_bridge, new_players_bridge, page_display
import selection_bridge, team_choice_bridge

proc standInForAll*(computer: Computer; keptBugs: set[Bug]) =
  ## Show the port's pages instead of the original's from now on, but with the bugs to be kept, and
  ## follow the port's rules.
  let display = computer.newHostDisplay
  computer.showTeamChoice(display)
  computer.showSquads(display)
  computer.showTactics(display)
  computer.showPlayers(display, keptBugs)
  computer.showTransfers(display, keepsWrongYear = wrongTransferYear in keptBugs)
  computer.showSearches(display, keepsWrongAges = wrongSearchAges in keptBugs)
  computer.showDeals(display, keptBugs)
  computer.chooseTeams
  computer.completePlayers
  computer.beginPlayers
  computer.developPlayers
  computer.injurePlayers
  computer.passDays
  computer.noteSeasons
  computer.listNewNames
  computer.findFixtures
  computer.fillUpTeams
