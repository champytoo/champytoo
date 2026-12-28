## All that the port does itself while the original does the rest.

import sim/bugs
from sim/impression import misjudge
import
  beginnings_bridge,
  board_comments_bridge,
  boards_bridge,
  careers_bridge,
  club_questions_bridge,
  completion_bridge,
  computer,
  day_matches_bridge,
  fixtures_bridge,
  history_files,
  injuries_bridge,
  manager_career_bridge,
  manager_careers,
  market_bridge,
  match_day_bridge,
  message_bridge,
  new_names_bridge,
  new_players_bridge,
  page_display,
  permits_bridge,
  report_bridge,
  selection_bridge,
  team_choice_bridge,
  typing_bridge,
  year_bridge

proc standInForAll*(computer: Computer; keptBugs: set[Bug]) =
  ## Show the port's pages instead of the original's from now on, but with the bugs to be kept, and
  ## follow the port's rules.
  let display = computer.newHostDisplay
  computer.runYears(display)
  computer.runMatchDays(display)
  computer.answerAboutClubs
  computer.permitPlayers
  let market = computer.followMarket
  market.books.marksExchanges = exchangeByTribunal in keptBugs
  computer.keepHistories
  computer.showManagers(display, keptBugs)
  computer.showTyping(display)
  computer.showMessages(display)
  computer.showTeamChoice(display)
  computer.showReports(display)
  computer.chooseTeams
  computer.holdMatches(display, keptBugs)
  computer.completePlayers
  market.beginPlayers(misjudge(forgottenPrime in keptBugs, ignoredSkills in keptBugs))
  computer.injurePlayers
  computer.noteSeasons
  computer.listNewNames
  computer.findFixtures
  computer.fillUpTeams
  let boards = computer.newBoards
  computer.noteCareers
  computer.listenToBoards(display, boards)
  computer.commentForBoards(display, boards)
  market.runMarket
