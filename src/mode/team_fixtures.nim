## Let the player look at the matches of a team, and arrange or call off friendly ones.

import std/options
import ../sim/[friendlies, teams]
import ../ui/[bars, dates, display, team_fixtures]
import arranging, day_fixtures, fixture_office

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

proc listDays(page: var TeamPage; office: FixtureOffice) =
  ## Find all days to show, and begin where the season is now.
  page.days.setLen(0)
  let today = office.game.today.get
  var current = none(int)
  var date = Date(year: office.game.season, month: seasonStart.month, day: seasonStart.day)
  while true:
    let fixtures = office.fixturesOn(date, some(page.team))
    if fixtures.len > 0 or page.kind == wholeSeason:
      let fixture = if fixtures.len > 0: some(fixtures[0]) else: none(Fixture)
      if date == today or current.isNone and fixture.isSome and not fixture.get.isPlayed:
        current = some(page.days.len)
      page.days.add TeamDay(date: date, fixture: fixture)
    if date.isEndOfSeason: break
    date = date.dayAfter
  page.page = if current.isSome: current.get div daysPerPage else: page.countPages - 1

proc findUse(office: FixtureOffice; page: TeamPage; date: Date): DayUse =
  ## What a day without a match is good for.
  if page.opponent.isNone: return freeDay
  let opponent = page.opponent.get
  template canPlay(team: ClubId): bool =
    office.game.canPlayFriendly(team, date, office.fixturesOn, office.leagueDays)
  if not canPlay(page.team): unsuitableDay
  elif not canPlay(opponent): refusedDay
  elif office.game.isLedByHuman(opponent) or
      office.game.wantsFriendly(opponent, page.team, page.isHome, date, office.fixturesOn):
    offeredDay
  else: refusedDay

proc showPage(page: var TeamPage; office: FixtureOffice; display: Display) =
  let first = page.page * daysPerPage
  let shown = first ..< min(first + daysPerPage, page.days.len)
  page.isCancelling = false
  office.refresh([page.team])
  if page.opponent.isSome: office.refresh([page.opponent.get])
  for i in shown:
    if page.days[i].fixture.isSome: office.refreshWithNations(page.days[i].fixture.get.teams)
    else: page.days[i].use = office.findUse(page, page.days[i].date)
  display.show(teamFixturesPage(display.lettering, office.game, TeamView(
    team: page.team, kind: page.kind, opponent: page.opponent,
    isManaged: office.game.isLedByHuman(page.team), days: page.days[shown],
    page: page.page + 1, pageCount: page.countPages)))

proc switchCancelling(page: var TeamPage; display: Display): Step =
  ## Let clicks call off matches, or no longer.
  page.isCancelling = not page.isCancelling
  display.change(cancelButtonAlone(display.lettering, page.isCancelling))
  display.letClubsOpen(not page.isCancelling)
  wait

proc callOff(page: var TeamPage; office: FixtureOffice; display: Display; fixture: Fixture): Step =
  ## Cancel a match, if it is a friendly one and the player is sure.
  const title = "Cancel Fixture"
  let team = page.team
  if fixture.competition notin office.game.friendlies:
    display.tell(Message(team: team, title: title,
                         text: "You are only allowed to cancel friendly matches."))
    return showAgain
  let opponent = office.game.clubs[fixture.teams[fixture.otherSide(team)]].englishLongName
  if not display.confirm(Message(team: team, title: title,
      text: "Cancel the friendly match against " & opponent & " on " &
        fixture.date.weekday.describeLong(fixture.date) & " ?")):
    return showAgain
  office.removeFixture(fixture)
  let count = office.game.clubs[team].cancelledFriendlies
  if count < mostCancelled: office.storeCancelled(team, count + 1)
  page.opponent = none(ClubId)
  listAgain

proc arrangeFriendly(page: var TeamPage; office: FixtureOffice; display: Display;
                     date: Date): Step =
  ## Agree on a match with the chosen opponent. Somebody who manages it is asked, too.
  let (team, opponent) = (page.team, page.opponent.get)
  let place = if page.isHome: " home" else: "n away"
  if not display.confirm(Message(team: team, title: "Arrange Friendly",
      text: "Arrange a" & place & " friendly match with " &
        office.game.clubs[opponent].englishLongName & " on " &
        date.weekday.describeLong(date) & " ?")): return showAgain
  if office.game.isLedByHuman(opponent) and not display.confirm(Message(
      team: opponent, title: "Accept Friendly",
      text: "Accept " & office.game.clubs[team].englishShortName &
        "'s offer of a friendly match ?")): return showAgain
  let teams = if page.isHome: [team, opponent] else: [opponent, team]
  office.book(Proposal(competition: office.game.findFriendlyCompetition(teams), teams: teams), date)
  page.opponent = none(ClubId)
  listAgain

proc chooseOpponent(page: var TeamPage; office: FixtureOffice; isHome: bool): Step =
  page.opponent = office.chooseOpponent(page.team)
  if page.opponent.isSome: page.isHome = isHome
  listAgain

proc turnPage(page: var TeamPage; step: int): Step =
  if page.page + step notin 0 ..< page.countPages: return wait
  page.page += step
  showAgain

proc followDay(page: var TeamPage; office: FixtureOffice; display: Display; number: int): Step =
  ## Do what a click on one of the days asks for.
  template isIn(first: TeamTarget): bool = number in ord(first) ..< ord(first) + daysPerPage
  template day(first: TeamTarget): TeamDay =
    page.days[page.page * daysPerPage + number - ord(first)]
  if isIn(opponentName) and page.isCancelling:
    return page.callOff(office, display, day(opponentName).fixture.get)
  if isIn(matchReport) and not page.isCancelling:
    office.openReport(display, day(matchReport).fixture.get)
  elif isIn(offeredMatch) and not page.isCancelling:
    return page.arrangeFriendly(office, display, day(offeredMatch).date)
  showAgain

proc follow(page: var TeamPage; office: FixtureOffice; display: Display; number: int): Step =
  case number
  of doneTarget: leave
  of ord(printButton): wait
  of ord(homeButton), ord(awayButton):
    page.chooseOpponent(office, isHome = number == ord(homeButton))
  of ord(cancelButton): page.switchCancelling(display)
  of ord(playedDaysButton), ord(wholeSeasonButton):
    let kind = CalendarView.clicked(number, ord(playedDaysButton))
    if kind == page.kind: return wait
    page.kind = kind
    page.opponent = none(ClubId)
    listAgain
  of ord(previousScreen): page.turnPage(-1)
  of ord(nextScreen): page.turnPage(1)
  else: page.followDay(office, display, number)

proc showTeamFixtures*(office: FixtureOffice; display: Display; team: ClubId) =
  ## Show the matches of a team until the player leaves.
  var page = TeamPage(team: team)
  var step = listAgain
  while step != leave:
    if step in {showAgain, listAgain}:
      office.lookAgain
      if step == listAgain: page.listDays(office)
      page.showPage(office, display)
    step = page.follow(office, display, display.ask)
