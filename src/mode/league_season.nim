## The first day of a season in a league: who plays in it, when its rounds are, and all matches.

import std/options
import ../sim/[draws, expectations, league_plans, league_rounds, neighbors_apart, round_robin,
    season_days]
import ../ui/display
import arranging, competition_office, fixture_office

proc findClubs*(office: CompetitionOffice; country: Country; division: CompetitionId): seq[ClubId] =
  ## The clubs that a division has now.
  let nation = office.game.leagues[country].nations[0]
  office.refreshClubs
  for id, club in office.game.clubs:
    if club.nation == some(nation) and club.division == some(division): result.add id

proc expect*(office: CompetitionOffice; competition: CompetitionId; teams: seq[ClubId]) =
  ## Decide what place each team should reach.
  var standings: seq[int]
  for team in teams: standings.add office.findStanding(team)
  for expectation in office.game.expectPlaces(competition, teams, standings):
    office.storeExpectedPlace(expectation.team, competition, expectation.place)

proc pause(office: CompetitionOffice; plan: LeaguePlan; season: int) =
  ## Keep the days free on which nobody plays in winter.
  if plan.pause.isNone: return
  func find(day: SeasonDay): Date =
    if plan.pause.get.isFixed: day.dateIn(season) else: day.dateFor(season)
  var date = plan.pause.get.first.find
  while date != plan.pause.get.last.find:
    for division in plan.pausing:
      office.reserveDay(date, office.game.famous[division], isPause = true)
    date = date.dayAfter

proc planRounds(office: CompetitionOffice; plan: LeaguePlan; division: CompetitionId; count: int) =
  ## Decide when the season of a league begins and ends, and give each round its day.
  let season = office.game.season
  let (first, last) = (plan.first.dateFor(season), plan.last.dateFor(season))
  office.pause(plan, season)
  let onSundays = office.game.competitions[division].playsOnSundays
  let days = findRounds(first, last, count, onSundays, proc (date: Date): bool =
    {.cast(noSideEffect).}: office.isOpen(date, division))
  for day in days: office.reserveDay(day.dayAfter, division, isPause = false)
  template competition: untyped = office.game.competitions[division]
  (competition.starts, competition.ends) = (some(first), some(last))
  if competition.rounds.len < days.len: competition.rounds.setLen(days.len)
  for i, day in days: competition.rounds[i] = CompetitionRound(date: some(day))
  office.storeCompetition(division)

proc drawPlaces(office: CompetitionOffice; plan: LeaguePlan; division: CompetitionId;
                clubs: seq[ClubId]) =
  ## Give each club a place in the plan of the matches.
  office.enterDraw(division, clubs)
  var random = office.readRandom
  let drawn = clubs.drawOrder(random)
  office.storeRandom(random)
  for club in clubs: office.refreshGround(club)
  var table = LeagueTable(matches: (clubs.len - 1) * plan.meetings, goUp: plan.goUp,
                          playToGoUp: plan.playToGoUp, playToStay: plan.playToStay,
                          goDown: plan.goDown)
  for club in office.game.keepNeighborsApart(drawn): table.lines.add Standing(club: club)
  office.storeTable(division, 0, table)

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

proc arrangeMatches(office: CompetitionOffice; display: Display; plan: LeaguePlan;
                    division: CompetitionId) =
  ## Put all matches of a season into the calendar.
  let table = office.readTable(division)
  let season = office.game.competitions[division]
  let matchesInRound = table.lines.len div 2
  for i, places in listMatches(table.lines.len, plan.meetings):
    let round = i div matchesInRound
    if round >= table.matches: break
    var wish = plan.planMatch(season, season.rounds[round].date.get)
    let teams = [table.lines[places[homeSide]].club, table.lines[places[awaySide]].club]
    wish.proposal = Proposal(competition: division, round: 0, teams: teams)
    office.fixtures.arrange(display, wish)

proc orderByName*(office: CompetitionOffice; competition: CompetitionId; group = 0) =
  ## Before the first match, a table is in the order of the alphabet.
  var table = office.readTable(competition, group)
  for line in table.lines: office.refresh(line.club)
  let game = office.game
  table.orderByName(proc (club: ClubId): string = game.clubs[club].englishShortName)
  office.storeTable(competition, group, table)

proc beginLeague*(office: CompetitionOffice; display: Display; plan: LeaguePlan) =
  ## Prepare the season of a league.
  let division = office.game.famous[plan.division]
  let clubs = office.findClubs(plan.country, division)
  office.startSeason(division, clubs)
  office.expect(division, clubs)
  office.planRounds(plan, division, (clubs.len - 1) * plan.meetings)
  office.drawPlaces(plan, division, clubs)
  office.arrangeMatches(display, plan, division)
  office.orderByName(division)
