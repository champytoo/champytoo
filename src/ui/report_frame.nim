## The frame of the pages about a match: the score above, and below it the ways to look at it.

import std/options
import ../sim/[games, teams]
import ../sim/matches/[matches, team_spirit]
import bars, languages, page

type
  ReportView* = enum
    ## What the page tells. The value is the number of the button that leads to it.
    homePlayersView, incidentsView, statisticsView, ratingsView, awayPlayersView

const
  tacticsTargets*: array[MatchSide, int] = [5, 6]
  reportArea* = area(20, 90, 601, 311)
  reportMargin* = 2

  teamAreas: array[MatchSide, Area] = [area(0, 5, 319, 50), area(321, 5, 319, 50)]
  goalAreas: array[MatchSide, Area] = [area(266, 9, 50, 42), area(586, 9, 50, 42)]
  viewBar = area(10, 414, 621, 31)
  noteHeight = 57 ## where the two notes below the teams are
  leftNote = 5
  rightNote = 635
  duringMatchWeights = [1, 3, 1]

func addTeams*(page: var Page; game: Game; match: Match) =
  ## Both teams in the colors they wear, with their goals.
  for side, team in match.teams:
    let colors = team.colors
    page.addBox(teamAreas[side], box(colors.background))
    page.writeLeft(teamAreas[side], " " & game.clubs[team.club.get].shortName,
                   style(title, colors.text).onBox(colors.background))
    page.addBox(goalAreas[side], box(white))
    page.writeCentered(goalAreas[side], [$team.goals], style(subtitle, black).onBox(white))
  page.addDate(game.weekday, game.today.get)

func describeGround*(game: Game; match: Match): string =
  ## Where a match is, and if both teams are far from home also whose ground it is.
  template venue: untyped = game.clubs[match.venue]
  result = venue.ground
  let kind = game.competitions[match.competition.get].kind
  if kind in {european, international} and
      not game.isAtHome(match.teams[homeSide].club.get, match.venue):
    let country = game.countryOf(match.venue)
    if country.isSome: result.add " (" & game.clubs[country.get].shortName & ")"

func describeTie(match: Match): string =
  ## The goals of both legs, and who is ahead if only those at the other's ground count.
  let (home, away) = (match.teams[homeSide], match.teams[awaySide])
  result = tr("{score} AG", context = "the goals of both legs",
              score = $home.goalsInTie & ":" & $away.goalsInTie)
  if match.isLevel and home.firstLegGoals != away.goals:
    result.add " " & (if away.goals < home.firstLegGoals: tr("(H)", context = "the home side")
                      else: tr("(A)", context = "the away side"))

func describeScore*(match: Match; hasShootout: bool): string =
  ## How the match stood after each of its parts, as far as they are over.
  func isOver(goals: array[MatchSide, int]): bool = goals[homeSide] >= 0
  func describe(goals: array[MatchSide, int]): string = $goals[homeSide] & ":" & $goals[awaySide]
  template goalsOf(part: untyped): array[MatchSide, int] =
    [match.teams[homeSide].score.part, match.teams[awaySide].score.part]
  let (half, full, extra, penalties) = (goalsOf(halfTime), goalsOf(fullTime), goalsOf(extraTime),
                                        goalsOf(shootout))
  result = ""
  if half.isOver: result.add tr("{score} HT", context = "at half time", score = half.describe)
  if full.isOver:
    result.add " " & tr("{score} FT", context = "at full time", score = full.describe)
  if extra.isOver:
    result.add " " & tr("{score} ET", context = "after extra time", score = extra.describe)
  if match.rules.isSecondLeg: result.add " " & match.describeTie
  if hasShootout:
    result.add " "
    if penalties.isOver:
      result.add tr("{score} PN", context = "on penalties", score = penalties.describe)

func addNotes*(page: var Page; left, right: string) =
  ## The two small boxes below the teams.
  if left != "": page.addNote(leftNote, noteHeight, left)
  if right != "": page.addNote(rightNote, noteHeight, right, toLeft = true)

func addViews(page: var Page; game: Game; match: Match; current: ReportView) =
  ## The buttons for the other ways to look at the match.
  template nameOf(side: MatchSide): string = game.clubs[match.teams[side].club.get].shortName
  var buttons: seq[BarButton]
  for view in ReportView:
    let texts = case view
      of homePlayersView: @[homeSide.nameOf, tr"Player Stats"]
      of incidentsView: tr"Match Incidents".inRows
      of statisticsView: tr"Match Stats".inRows
      of ratingsView: tr"Player Ratings".inRows
      of awayPlayersView: @[awaySide.nameOf, tr"Player Stats"]
    buttons.add barButton(some(ord(view)), texts, tiny,
                          if view == current: softYellow else: silver,
                          if view == current: darkGray else: gray)
  page.addBar(viewBar, buttons)

func isRunning*(game: Game; match: Match): bool =
  ## Is the match going on right now?
  game.clubs[match.teams[homeSide].club.get].matchPhase == duringMatch

func addExit(page: var Page; game: Game; match: Match) =
  ## The button to leave the page, and during a match those to change the teams.
  if not game.isRunning(match):
    page.addDone
    return
  template tacticsButton(side: MatchSide): BarButton =
    barButton(some(tacticsTargets[side]),
              @[game.clubs[match.teams[side].club.get].shortName, tr"Tactics"], tiny)
  page.addBar(bottomBar, [tacticsButton(homeSide), doneButton, tacticsButton(awaySide)],
              duringMatchWeights)

func addButtons*(page: var Page; game: Game; match: Match; view: ReportView) =
  ## All below what the page tells.
  page.addViews(game, match, view)
  page.addExit(game, match)

func reportFrame*(lettering: Lettering; game: Game; report: MatchReport; title: string): Page =
  ## The page of a report down to where it tells something.
  template match: untyped = report.match
  result = newPage(lettering)
  result.addTeams(game, match)
  let place = tr("{occasion} From {ground}", occasion = report.occasion,
                 ground = game.describeGround(match))
  result.addNotes(place & (if title != "": "- " & title else: ""),
                  match.describeScore(hasShootout = match.teams[homeSide].score.shootout >= 0))
  result.addShade(reportArea)
