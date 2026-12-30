## All that ChampyToo does itself while the original does the rest.

import club_bridges, computer, fixtures_bridge, live_market, original_year, page_display,
       player_bridges, slots
import sim/bugs
from sim/transfers/worth import misjudgements

proc standInForAll*(computer: Computer; keptBugs: set[Bug]) =
  ## Show ChampyToo's pages instead of the original's from now on, but with the bugs to be kept, and
  ## follow ChampyToo's rules.
  let display = computer.newHostDisplay
  computer.runYears(display)
  computer.answerAboutClubs
  computer.permitPlayers
  let market = computer.followMarket
  market.books.marksExchanges = exchangeByTribunal in keptBugs
  computer.keepHistories
  computer.showManagers(display, keptBugs)
  computer.showTyping(display)
  computer.showMessages(display)
  computer.showTeamChoice(display)
  computer.chooseTeams
  computer.completePlayers
  market.beginPlayers(keptBugs.misjudgements)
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
