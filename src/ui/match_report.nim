## The page about a match, during it or later.

import std/options
import ../sim/games
import ../sim/matches/matches
import ../sim/teams/lineups
import match_incidents, match_statistics, page, player_numbers, report_frame
export ReportView, countTargets, isRunning, tacticsTargets

func reportPage*(lettering: Lettering; game: Game; report: MatchReport; view: ReportView;
                title: string): Page =
  ## The whole page.
  let lastShirt = lineupSize + game.competitions[report.match.competition.get].substitutes
  result = reportFrame(lettering, game, report, title)
  case view
  of homePlayersView: result.addCounts(report, homeSide, lastShirt)
  of awayPlayersView: result.addCounts(report, awaySide, lastShirt)
  of incidentsView: result.addIncidents(game, report)
  of statisticsView: result.addStatistics(report.match)
  of ratingsView: result.addRatings(report, lastShirt)
  result.addButtons(game, report.match, view)
