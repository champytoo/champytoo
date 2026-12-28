## The first day of a season in a league: who plays in it, when its rounds are, and all matches.

import std/options
import ../../sim/season_days
import ../../sim/clubs/expectations
import ../../sim/competitions/[draws, league_plans, league_rounds, neighbors_apart, round_robin]
import ../../sim/transfers/market
import ../../ui/display
import ../matches/[arranging, match_planner]
import organizer

proc findClubs*(organizer: Organizer; country: Country; division: CompetitionId): seq[ClubId] =
  ## The clubs that a division has now.
  let nation = organizer.game.leagues[country].nations[0]
  result = @[]
  for id, club in organizer.game.clubs:
    if club.nation == some(nation) and club.division == some(division): result.add id

proc expect*(organizer: Organizer; competition: CompetitionId; teams: seq[ClubId]) =
  ## Decide what place each team should reach.
  var standings: seq[int]
  for team in teams: standings.add organizer.game.findPull(team)
  for expectation in organizer.game.expectPlaces(competition, teams, standings):
    organizer.expectedPlaceOf(expectation.team, competition) = expectation.place

proc pause(organizer: Organizer; plan: LeaguePlan; season: int) =
  ## Keep the days free on which nobody plays in winter.
  if plan.pause.isNone: return
  func find(day: SeasonDay): Date =
    if plan.pause.get.isFixed: day.dateIn(season) else: day.dateFor(season)
  var date = plan.pause.get.first.find
  while date != plan.pause.get.last.find:
    for division in plan.pausing:
      organizer.reserveDay(date, organizer.game.famous[division], isPause = true)
    date = date.dayAfter

proc planRounds(organizer: Organizer; plan: LeaguePlan; division: CompetitionId; count: int) =
  ## Decide when the season of a league begins and ends, and give each round its day.
  let season = organizer.game.season
  let (first, last) = (plan.first.dateFor(season), plan.last.dateFor(season))
  organizer.pause(plan, season)
  let onSundays = organizer.game.competitions[division].playsOnSundays
  let days = findRounds(first, last, count, onSundays, proc (date: Date): bool =
    organizer.isOpen(date, division))
  for day in days: organizer.reserveDay(day.dayAfter, division, isPause = false)
  template competition: untyped = organizer.game.competitions[division]
  (competition.starts, competition.ends) = (some(first), some(last))
  if competition.rounds.len < days.len: competition.rounds.setLen(days.len)
  for i, day in days: competition.rounds[i] = CompetitionRound(date: some(day))

proc drawPlaces(organizer: Organizer; plan: LeaguePlan; division: CompetitionId;
                clubs: seq[ClubId]) =
  ## Give each club a place in the plan of the matches.
  organizer.enterDraw(division, clubs)
  let drawn = clubs.drawOrder(organizer.random)
  var table = LeagueTable(matches: (clubs.len - 1) * plan.meetings, goUp: plan.goUp,
                          playToGoUp: plan.playToGoUp, playToStay: plan.playToStay,
                          goDown: plan.goDown,
                          pointsPerWin: organizer.game.competitions[division].pointsPerWin)
  for club in organizer.game.keepNeighborsApart(drawn): table.lines.add Standing(club: club)
  organizer.tableOf(division) = table

func planMatch(plan: LeaguePlan; season: Competition; date: Date): Arrangement =
  ## When a match of a round should be, and where to look for a day if that does not do.
  const (winter, march, newYear) = (1 .. 2, 3, 1 .. 7)
  result = Arrangement(start: date)
  case plan.dayChoice
  of onRoundDay: discard
  of offSaturdays:
    if date.weekday == saturday:
      if date.month in winter: result.start = date.dayBefore
      elif date.month == march: result.start = date.dayAfter
  of earlyInYear:
    if date.month in newYear:
      result.direction = backward
      result.limit = some(Date(year: date.year, month: season.starts.get.month,
                               day: season.starts.get.day))
    else: result.limit = some(Date(year: date.year, month: 1, day: 31))

proc arrangeMatches(organizer: Organizer; display: Display; plan: LeaguePlan;
                    division: CompetitionId) =
  ## Put all matches of a season into the calendar.
  let table = organizer.tableOf(division)
  let season = organizer.game.competitions[division]
  let matchesInRound = table.lines.len div 2
  for i, places in listMatches(table.lines.len, plan.meetings):
    let round = i div matchesInRound
    if round >= table.matches: break
    var wish = plan.planMatch(season, season.rounds[round].date.get)
    let teams = [table.lines[places[homeSide]].club, table.lines[places[awaySide]].club]
    wish.proposal = Proposal(competition: division, round: 0, teams: teams)
    organizer.planner.arrange(display, wish)

proc orderByName*(organizer: Organizer; competition: CompetitionId; group = 0) =
  ## Before the first match, a table is in the order of the alphabet.
  organizer.tableOf(competition, group).orderByName(
    proc (club: ClubId): string = organizer.game.clubs[club].englishShortName)

proc beginLeague*(organizer: Organizer; display: Display; plan: LeaguePlan) =
  ## Prepare the season of a league.
  let division = organizer.game.famous[plan.division]
  let clubs = organizer.findClubs(plan.country, division)
  organizer.startSeason(division, clubs)
  organizer.expect(division, clubs)
  organizer.planRounds(plan, division, (clubs.len - 1) * plan.meetings)
  organizer.drawPlaces(plan, division, clubs)
  organizer.arrangeMatches(display, plan, division)
  organizer.orderByName(division)
