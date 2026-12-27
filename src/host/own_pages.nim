## All that the port does itself while the original does the rest.

import
  aftermath_bridge,
  arranging_bridge,
  awards_bridge,
  beginnings_bridge,
  careers_bridge,
  club_info_bridge,
  club_records_bridge,
  club_tables_bridge,
  completion_bridge,
  computer,
  deals_bridge,
  development_bridge,
  fixes,
  fixtures_bridge,
  health_bridge,
  injuries_bridge,
  match_bridge,
  menus_bridge,
  new_names_bridge,
  new_players_bridge,
  page_display,
  player_bridge,
  report_bridge,
  search_bridge,
  selection_bridge,
  squad_bridge,
  start_bridge,
  tactics_bridge,
  team_choice_bridge,
  transfers_bridge,
  typing_bridge

proc standInForAll*(computer: Computer; keptBugs: set[Bug]) =
  ## Show the port's pages instead of the original's from now on, but with the bugs to be kept, and
  ## follow the port's rules.
  let display = computer.newHostDisplay
  computer.showStart(display, keptBugs)
  computer.showMenus(display, keptBugs)
  computer.showTyping(display)
  computer.showTeamChoice(display)
  computer.showSquads(display)
  computer.showTactics(display)
  computer.showReports(display)
  computer.showPlayers(display, keptBugs)
  computer.showTransfers(display, keepsWrongYear = wrongTransferYear in keptBugs)
  computer.showClubTables(display, keptBugs)
  computer.showSearches(display, keepsWrongAges = wrongSearchAges in keptBugs)
  computer.showDeals(display, keptBugs)
  computer.showAwards(display)
  computer.showClubInfo(display, keptBugs)
  computer.giveAwards(keptBugs)
  computer.chooseTeams
  computer.prepareMatches
  computer.playMatches(display, keptBugs)
  computer.settleMatches
  computer.noteBestSeasons
  computer.completePlayers
  computer.beginPlayers
  computer.developPlayers
  computer.injurePlayers
  computer.passDays
  computer.noteSeasons
  computer.listNewNames
  computer.findFixtures
  computer.arrangeMatches(display)
  computer.fillUpTeams
