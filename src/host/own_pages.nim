## All that the port does itself while the original does the rest.

import
  arranging_bridge,
  awards_bridge,
  beginnings_bridge,
  best_players_bridge,
  board_comments_bridge,
  boards_bridge,
  call_up_bridge,
  careers_bridge,
  closing_bridge,
  club_days_bridge,
  club_info_bridge,
  club_questions_bridge,
  club_records_bridge,
  club_tables_bridge,
  club_years_bridge,
  competition_days_bridge,
  competition_info_bridge,
  completion_bridge,
  computer,
  cups_bridge,
  day_matches_bridge,
  deals_bridge,
  european_places_bridge,
  fixes,
  fixture_pages_bridge,
  fixtures_bridge,
  friendlies_bridge,
  health_bridge,
  injuries_bridge,
  job_market_bridge,
  manager_career_bridge,
  manager_careers,
  manager_years_bridge,
  leagues_bridge,
  market_bridge,
  match_day_bridge,
  menus_bridge,
  message_bridge,
  national_squads_bridge,
  new_names_bridge,
  new_players_bridge,
  page_display,
  permits_bridge,
  player_bridge,
  report_bridge,
  results_bridge,
  saving_bridge,
  schedules_bridge,
  search_bridge,
  season_bridge,
  season_start_bridge,
  selection_bridge,
  squad_bridge,
  start_bridge,
  successors_bridge,
  tables_bridge,
  tactics_bridge,
  team_choice_bridge,
  transfers_bridge,
  typing_bridge,
  year_bridge

proc standInForAll*(computer: Computer; keptBugs: set[Bug]) =
  ## Show the port's pages instead of the original's from now on, but with the bugs to be kept, and
  ## follow the port's rules.
  let display = computer.newHostDisplay
  computer.runYears(display)
  computer.runCompetitions
  computer.runMatchDays(display)
  computer.settleMatches(display)
  computer.closeSeasons(display)
  computer.answerAboutClubs
  computer.permitPlayers
  let market = computer.followMarket
  market.books.marksExchanges = exchangeByTribunal in keptBugs
  let associations = computer.newAssociations(display, keptBugs)
  computer.showStart(display, keptBugs)
  computer.saveGames(display)
  computer.showMenus(display, keptBugs)
  computer.showManagers(display, keptBugs)
  computer.showTyping(display)
  computer.showMessages(display)
  computer.showTeamChoice(display)
  computer.showSquads(display)
  computer.showTactics(display)
  computer.showReports(display)
  computer.showPlayers(display, keptBugs)
  computer.showTransfers(display, keepsWrongYear = wrongTransferYear in keptBugs)
  computer.showClubTables(display, keptBugs)
  computer.showBestPlayers(display, keptBugs)
  computer.showCompetitions(display)
  market.showSearches(display, keepsWrongAges = wrongSearchAges in keptBugs)
  market.showDeals(display, keptBugs)
  computer.showAwards(display)
  computer.showClubInfo(display, keptBugs)
  computer.giveAwards(display, keptBugs)
  computer.shareEuropeanPlaces(display)
  computer.chooseTeams
  computer.holdMatches(display, keptBugs)
  computer.noteBestSeasons
  market.passClubDays(forgetsReopening = silentReopening in keptBugs)
  computer.completePlayers
  market.beginPlayers(forgetsPrime = forgottenPrime in keptBugs)
  market.endSeasons(forgetsPrime = forgottenPrime in keptBugs)
  computer.beginYears
  computer.retireManagers
  computer.replaceManagers(keptBugs)
  computer.injurePlayers
  market.passDays(associations, forgetsPrime = forgottenPrime in keptBugs)
  computer.noteSeasons
  computer.listNewNames
  computer.findFixtures
  computer.arrangeMatches(display)
  computer.arrangeFriendlies
  computer.makeSchedules
  computer.showFixtures(display)
  computer.playLeagues(display)
  computer.playCups(display, keptBugs)
  computer.showTablePages(display)
  computer.fillUpTeams
  computer.nameNationalSquads(associations)
  computer.showCallUps(associations)
  computer.startSeasons(display, associations)
  let boards = computer.newBoards
  computer.noteCareers
  computer.listenToBoards(display, boards)
  computer.commentForBoards(display, boards)
  market.fillJobs(display, boards, keptBugs)
  market.runMarket
