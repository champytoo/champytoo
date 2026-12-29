## Let the player look at matches, those of a day or of a team, and arrange friendly ones.

import std/[options, sets]
import ../../sim/teams
import ../../sim/competitions/[competition_ranks, friendlies, match_days]
import ../../ui/[display, fixtures, languages, names, page_parts, wording]
import arranging

# --- Day fixtures ---
# Let the player look at the matches of a day.

type
  DayWish* = object
    ## What somebody wants to see.
    date*: Date
    team*: Option[ClubId] ## the page with this team comes first
    competition*: Option[CompetitionId] ## or the one with this competition
    canChangeDate*: bool
  DayStep = enum
    ## What comes after a click.
    showDay, leaveDay, changeDate

proc sortDay*(planner: MatchPlanner; date: Date): seq[Fixture] =
  ## Put the matches of a day in order, and return them.
  let fixtures = planner.fixturesOn(date, none(ClubId))
  let findGroup = proc (team: ClubId; competition: CompetitionId): Option[int] {.gcsafe.} =
    let place = planner.findPlace(team, competition)
    if place.isSome: some(place.get.group) else: none(int)
  planner.world.calendar.order(date, planner.game.sortFixtures(fixtures, findGroup))
  planner.fixturesOn(date, none(ClubId))

func isWanted(game: Game; fixture: Fixture; wish: DayWish): bool =
  let id = some(fixture.competition)
  wish.team.isSome and wish.team.get in fixture.teams or
    wish.competition.isSome and (wish.competition == id or
                                 id in game.competitions[wish.competition.get].otherParts)

func findPart(game: Game; fixtures: seq[Fixture]; parts: seq[DayPart]; wish: DayWish): int =
  ## The page to begin with.
  for number, part in parts:
    for fixture in fixtures[part]:
      if game.isWanted(fixture, wish): return number
  0

proc describePlace(planner: MatchPlanner; fixture: Fixture; team: ClubId): string =
  ## What says how good a team is: its place in a league, or its group or its division in a cup.
  let id = fixture.competition
  template competition: untyped = planner.game.competitions[id]
  template club: untyped = planner.game.clubs[team]
  let place = planner.findPlace(team, id)
  if competition.kind == league: ordinal(if place.isSome: place.get.place + 1 else: 0)
  elif planner.game.isInTable(id, fixture.round):
    if place.isSome: competition.groupNames.nameGroup(place.get.group) else: ""
  elif competition.kind == domesticCup and club.division.isSome:
    planner.game.competitions[club.division.get].code
  else: ""

proc listMatch(planner: MatchPlanner; fixture: Fixture): ListedMatch =
  result.fixture = fixture
  for side, team in fixture.teams:
    result.marks[side] = planner.describePlace(fixture, team)
  if planner.game.round(fixture.competition, fixture.round).leg == secondLeg:
    result.firstLeg = some(planner.game.findFirstLeg(fixture, planner.fixturesOn))

proc findOtherDate(planner: MatchPlanner; wish: DayWish; direction: SearchDirection): Option[Date] =
  ## The next day, or the one before, with a match of the same team or competition.
  if wish.date.isEndOfSeason(direction): return
  let start = if direction == forward: wish.date.dayAfter else: wish.date.dayBefore
  let search = FixtureSearch(club: wish.team, competition: wish.competition)
  let found = search.findNext(start, direction, none(int), planner.game, planner.fixturesOn)
  if found.fixture.isSome: some(found.date) else: none(Date)

proc findDay*(planner: MatchPlanner; competition: CompetitionId; direction: SearchDirection):
             Option[Date] =
  ## The next day with a match of a competition from today on, or the last one before today.
  let today = planner.game.today.get
  let start = if direction == forward: today else: today.dayBefore
  if start.isEndOfSeason(forward) and direction == backward: return
  let search = FixtureSearch(competition: some(competition))
  let found = search.findNext(start, direction, none(int), planner.game, planner.fixturesOn)
  if found.fixture.isSome: some(found.date) else: none(Date)

proc openReport*(planner: MatchPlanner; display: Display; fixture: Fixture) =
  ## Show how a match went, if anybody wrote it down.
  if fixture.report.isSome: planner.doors.openReport(planner.world.reports[fixture.report.get - 1])
  else: display.tell(Message(competition: some(fixture.competition),
                             text: tr"No stats available for this match", isLine: true))

proc follow(planner: MatchPlanner; display: Display; number: int; fixtures: seq[ListedMatch]) =
  ## Do what a click on one of the matches asks for.
  template isIn(first: DayTarget): bool = number in ord(first) ..< ord(first) + targetsOfKind
  if number == ord(viewTable):
    planner.doors.openTable(fixtures[0].fixture.competition, none(ClubId))
  elif isIn(toBeShown):
    var fixture = fixtures.findRow(planner.game, number - ord(toBeShown)).fixture
    fixture.isToBeShown = not fixture.isToBeShown
    planner.world.calendar.change(fixture)
  elif isIn(report):
    planner.openReport(display, fixtures.findRow(planner.game, number - ord(report)).fixture)

proc browseDay(planner: MatchPlanner; display: Display; wish: var DayWish;
               seen: var HashSet[ClubId]): DayStep =
  ## Show the pages of a day until the player leaves or wants to see another one.
  let sorted = planner.sortDay(wish.date)
  result = leaveDay
  if sorted.len == 0: return
  let parts = planner.game.splitDay(sorted)
  var page = planner.game.findPart(sorted, parts, wish)
  while true:
    let all = planner.fixturesOn(wish.date, none(ClubId))
    let fixtures = all[parts[page]]
    var view = DayView(date: wish.date, page: page + 1, pageCount: parts.len,
                       rows: planner.game.countRoom(fixtures, last = all[parts[^1]]),
                       buttons: if wish.canChangeDate: dateButtons else: tableButton)
    for fixture in fixtures:
      view.part.add planner.listMatch(fixture)
      for team in fixture.teams: seen.incl team
    display.show(dayPage(display.lettering, planner.game, view))
    var isWaiting = true
    while isWaiting:
      isWaiting = false
      let number = display.ask
      case number
      of doneTarget: return
      of ord(earlierDate), ord(laterDate):
        let direction = if number == ord(laterDate): forward else: backward
        let date = planner.findOtherDate(wish, direction)
        if date.isSome:
          wish.date = date.get
          return changeDate
        isWaiting = true
      of ord(previousPage), ord(nextPage):
        let next = if number == ord(nextPage): page + 1 else: page - 1
        if next in parts.low .. parts.high: page = next
        else: isWaiting = true
      else: planner.follow(display, number, view.part)
    discard planner.sortDay(wish.date)

proc showDay*(planner: MatchPlanner; display: Display; wish: DayWish; seen: var HashSet[ClubId]) =
  ## Show the matches of a day, and of others if the player goes there. The teams that were on a
  ## page are added to those already seen.
  var current = wish
  while planner.browseDay(display, current, seen) == changeDate: discard

# --- Team fixtures ---
# Let the player look at the matches of a team, and arrange or call off friendly ones.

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
  TeamStep = enum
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

proc switchCancelling(page: var TeamPage; display: Display): TeamStep =
  ## Let clicks call off matches, or no longer.
  page.isCancelling = not page.isCancelling
  display.change(cancelButtonAlone(display.lettering, page.isCancelling))
  display.letClubsOpen(not page.isCancelling)
  wait

proc callOff(page: var TeamPage; planner: MatchPlanner; display: Display;
    fixture: Fixture): TeamStep =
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
                     date: Date): TeamStep =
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

proc chooseOpponent(page: var TeamPage; planner: MatchPlanner; isHome: bool): TeamStep =
  page.opponent = planner.chooseOpponent(page.team)
  if page.opponent.isSome: page.isHome = isHome
  listAgain

proc turnPage(page: var TeamPage; step: int): TeamStep =
  if page.page + step notin 0 ..< page.countPages: return wait
  page.page += step
  showAgain

proc followDay(page: var TeamPage; planner: MatchPlanner; display: Display; number: int): TeamStep =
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

proc follow(page: var TeamPage; planner: MatchPlanner; display: Display; number: int): TeamStep =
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
