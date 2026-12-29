## Let the player look at the matches of a team, and arrange or call off friendly ones.

import std/options
import ../../sim/teams
import ../../sim/competitions/friendlies
import ../../ui/[bars, dates, display, languages, team_fixtures]
import arranging, day_fixtures, match_planner

type
  TeamPage = object
    ## What the player looks at.
    team: ClubId
    kind: CalendarView
    days: seq[TeamDay] ## all of them
    page: int ## from 0
    opponent: Option[ClubId] ## for a friendly match
    isHome: bool ## the team, against that opponent
    isCancelling: bool ## a click on an opponent calls the match off
  Step = enum
    ## What comes after a click.
    wait, showAgain, listAgain, leave

const
  mostCancelled = 10 ## friendly matches of a team that are counted
  seasonStart = (month: 7, day: 16)

func countPages(page: TeamPage): int = max(1, (page.days.len + daysPerPage - 1) div daysPerPage)

proc listDays(page: var TeamPage; planner: MatchPlanner) =
  ## Find all days to show, and begin where the season is now.
  page.days.setLen(0)
  let today = planner.game.today.get
  var current = none(int)
  var date = Date(year: planner.game.season, month: seasonStart.month, day: seasonStart.day)
  while true:
    let fixtures = planner.fixturesOn(date, some(page.team))
    if fixtures.len > 0 or page.kind == wholeSeason:
      let fixture = if fixtures.len > 0: some(fixtures[0]) else: none(Fixture)
      if date == today or current.isNone and fixture.isSome and not fixture.get.isPlayed:
        current = some(page.days.len)
      page.days.add TeamDay(date: date, fixture: fixture)
    if date.isEndOfSeason: break
    date = date.dayAfter
  page.page = if current.isSome: current.get div daysPerPage else: page.countPages - 1

proc findUse(planner: MatchPlanner; page: TeamPage; date: Date): DayUse =
  ## What a day without a match is good for.
  if page.opponent.isNone: return freeDay
  let opponent = page.opponent.get
  template canPlay(team: ClubId): bool =
    planner.game.canPlayFriendly(team, date, planner.fixturesOn, planner.leagueDays)
  if not canPlay(page.team): unsuitableDay
  elif not canPlay(opponent): refusedDay
  elif planner.game.isLedByHuman(opponent) or
      planner.game.wantsFriendly(opponent, page.team, page.isHome, date, planner.fixturesOn):
    offeredDay
  else: refusedDay

proc showPage(page: var TeamPage; planner: MatchPlanner; display: Display) =
  let first = page.page * daysPerPage
  let shown = first ..< min(first + daysPerPage, page.days.len)
  page.isCancelling = false
  for i in shown:
    if page.days[i].fixture.isNone: page.days[i].use = planner.findUse(page, page.days[i].date)
  display.show(teamFixturesPage(display.lettering, planner.game, TeamView(
    team: page.team, kind: page.kind, opponent: page.opponent,
    isManaged: planner.game.isLedByHuman(page.team), days: page.days[shown],
    page: page.page + 1, pageCount: page.countPages)))

proc switchCancelling(page: var TeamPage; display: Display): Step =
  ## Let clicks call off matches, or no longer.
  page.isCancelling = not page.isCancelling
  display.change(cancelButtonAlone(display.lettering, page.isCancelling))
  display.letClubsOpen(not page.isCancelling)
  wait

proc callOff(page: var TeamPage; planner: MatchPlanner; display: Display; fixture: Fixture): Step =
  ## Cancel a match, if it is a friendly one and the player is sure.
  let title = tr"Cancel Fixture"
  let team = page.team
  if fixture.competition notin planner.game.friendlies:
    display.tell(Message(team: team, title: title,
                         text: tr"You are only allowed to cancel friendly matches."))
    return showAgain
  let opponent = planner.game.clubs[fixture.teams[fixture.otherSide(team)]].englishLongName
  if not display.confirm(Message(team: team, title: title,
      text: tr("Cancel the friendly match against {opponent} on {day} ?", opponent = opponent,
               day = fixture.date.weekday.describeLong(fixture.date)))):
    return showAgain
  planner.world.calendar.remove(fixture.date, fixture.place)
  template count: untyped = planner.game.clubs[team].cancelledFriendlies
  if count < mostCancelled: inc count
  page.opponent = none(ClubId)
  listAgain

proc arrangeFriendly(page: var TeamPage; planner: MatchPlanner; display: Display;
                     date: Date): Step =
  ## Agree on a match with the chosen opponent. Somebody who manages it is asked, too.
  let (team, opponent) = (page.team, page.opponent.get)
  let (name, day) = (planner.game.clubs[opponent].englishLongName,
                     date.weekday.describeLong(date))
  let question = if page.isHome: tr("Arrange a home friendly match with {opponent} on {day} ?",
                                    opponent = name, day = day)
                 else: tr("Arrange an away friendly match with {opponent} on {day} ?",
                          opponent = name, day = day)
  if not display.confirm(Message(team: team, title: tr"Arrange Friendly", text: question)):
    return showAgain
  if planner.game.isLedByHuman(opponent) and not display.confirm(Message(
      team: opponent, title: tr"Accept Friendly",
      text: tr("Accept {club}'s offer of a friendly match ?",
               club = planner.game.clubs[team].englishShortName))): return showAgain
  let teams = if page.isHome: [team, opponent] else: [opponent, team]
  let competition = planner.game.findFriendlyCompetition(teams)
  planner.book(Proposal(competition: competition, teams: teams), date)
  page.opponent = none(ClubId)
  listAgain

proc chooseOpponent(page: var TeamPage; planner: MatchPlanner; isHome: bool): Step =
  page.opponent = planner.chooseOpponent(page.team)
  if page.opponent.isSome: page.isHome = isHome
  listAgain

proc turnPage(page: var TeamPage; step: int): Step =
  if page.page + step notin 0 ..< page.countPages: return wait
  page.page += step
  showAgain

proc followDay(page: var TeamPage; planner: MatchPlanner; display: Display; number: int): Step =
  ## Do what a click on one of the days asks for.
  template isIn(first: TeamTarget): bool = number in ord(first) ..< ord(first) + daysPerPage
  template day(first: TeamTarget): TeamDay =
    page.days[page.page * daysPerPage + number - ord(first)]
  if isIn(opponentName) and page.isCancelling:
    return page.callOff(planner, display, day(opponentName).fixture.get)
  if isIn(matchReport) and not page.isCancelling:
    planner.openReport(display, day(matchReport).fixture.get)
  elif isIn(offeredMatch) and not page.isCancelling:
    return page.arrangeFriendly(planner, display, day(offeredMatch).date)
  showAgain

proc follow(page: var TeamPage; planner: MatchPlanner; display: Display; number: int): Step =
  case number
  of doneTarget: leave
  of ord(printButton): wait
  of ord(homeButton), ord(awayButton):
    page.chooseOpponent(planner, isHome = number == ord(homeButton))
  of ord(cancelButton): page.switchCancelling(display)
  of ord(playedDaysButton), ord(wholeSeasonButton):
    let kind = CalendarView.clicked(number, ord(playedDaysButton))
    if kind == page.kind: return wait
    page.kind = kind
    page.opponent = none(ClubId)
    listAgain
  of ord(previousScreen): page.turnPage(-1)
  of ord(nextScreen): page.turnPage(1)
  else: page.followDay(planner, display, number)

proc showTeamFixtures*(planner: MatchPlanner; display: Display; team: ClubId) =
  ## Show the matches of a team until the player leaves.
  var page = TeamPage(team: team)
  var step = listAgain
  while step != leave:
    if step in {showAgain, listAgain}:
      if step == listAgain: page.listDays(planner)
      page.showPage(planner, display)
    step = page.follow(planner, display, display.ask)
