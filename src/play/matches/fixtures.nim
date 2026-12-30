## Let the player look at matches, those of a day or of a team, and arrange friendly ones.

import std/[options, sets]
import ../../sim/[calendar, teams]
import ../../sim/competitions/[competition_ranks, friendlies, match_days]
import ../../ui/[display, fixtures, languages, list_pages, names, notices, page_parts, wording]
import ../../world/bookkeeping
import arranging

# --- Day fixtures ---
# Let the player look at the matches of a day.

type DayWish* = object
  ## What somebody wants to see.
  date*: Date
  team*: Option[ClubId] ## the page with this team comes first
  competition*: Option[CompetitionId] ## or the one with this competition
  canChangeDate*: bool

proc sortPlaces(planner: MatchPlanner; date: Date): seq[int] =
  ## The places of the matches of a day, in the order in which they are shown.
  let findGroup = proc (team: ClubId; competition: CompetitionId): Option[int] {.gcsafe.} =
    let place = planner.findPlace(team, competition)
    if place.isSome: some(place.get.group) else: none(int)
  planner.game.sortFixtures(planner.fixturesOn(date, none(ClubId)), findGroup)

proc sortDay*(planner: MatchPlanner; date: Date): seq[Fixture] =
  ## Put the matches of a day in order in the calendar, and return them. Do this only when they
  ## have been played, because they are played in the order of the calendar.
  planner.world.calendar.order(date, planner.sortPlaces(date))
  planner.fixturesOn(date, none(ClubId))

proc listDay(planner: MatchPlanner; date: Date): seq[Fixture] =
  ## The matches of a day in the order in which they are shown. With `changedByLooking` they are
  ## also played in this order.
  if changedByLooking in planner.kept: return planner.sortDay(date)
  let fixtures = planner.fixturesOn(date, none(ClubId))
  result = @[]
  for place in planner.sortPlaces(date): result.add fixtures[place]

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

proc findDay(planner: MatchPlanner; search: FixtureSearch; start: Date;
             direction: SearchDirection): Option[Date] =
  let found = search.findNext(start, direction, none(int), planner.game, planner.fixturesOn)
  if found.fixture.isSome: some(found.date) else: none(Date)

proc findOtherDate(planner: MatchPlanner; wish: DayWish; direction: SearchDirection): Option[Date] =
  ## The next day, or the one before, with a match of the same team or competition.
  if wish.date.isEndOfSeason(direction): return none(Date)
  let start = if direction == forward: wish.date.dayAfter else: wish.date.dayBefore
  planner.findDay(FixtureSearch(club: wish.team, competition: wish.competition), start, direction)

proc findDay*(planner: MatchPlanner; competition: CompetitionId; direction: SearchDirection):
             Option[Date] =
  ## The next day with a match of a competition from today on, or the last one before today.
  let today = planner.game.today.get
  let start = if direction == forward: today else: today.dayBefore
  if start.isEndOfSeason(forward) and direction == backward: return none(Date)
  planner.findDay(FixtureSearch(competition: some(competition)), start, direction)

proc openReport*(planner: MatchPlanner; fixture: Fixture) =
  ## Show how a match went, if anybody wrote it down.
  if fixture.report.isSome: planner.doors.openReport(planner.world.readReport(fixture.report.get))
  else: planner.display.tell(Message(competition: some(fixture.competition),
                                     text: tr"No stats available for this match", isLine: true))

proc follow(planner: MatchPlanner; number: int; matches: seq[ListedMatch]) =
  ## Do what a click on one of the matches asks for.
  template isIn(first: DayTarget): bool = number in ord(first) ..< ord(first) + targetsOfKind
  if number == ord(viewTable):
    planner.doors.openTable(matches[0].fixture.competition, none(ClubId))
  elif isIn(toBeShown):
    var fixture = matches.findRow(planner.game, number - ord(toBeShown)).fixture
    fixture.isToBeShown = not fixture.isToBeShown
    planner.world.calendar.change(fixture)
  elif isIn(report):
    planner.openReport(matches.findRow(planner.game, number - ord(report)).fixture)

proc viewPage(planner: MatchPlanner; wish: DayWish; parts: seq[DayPart]; page: int): DayView =
  ## One of the pages of a day, from 0.
  let all = planner.listDay(wish.date)
  let fixtures = all[parts[page]]
  result = DayView(date: wish.date, page: page + 1, pageCount: parts.len,
                   rows: planner.game.countRoom(fixtures, last = all[parts[^1]]),
                   buttons: if wish.canChangeDate: dateButtons else: tableButton)
  for fixture in fixtures: result.part.add planner.listMatch(fixture)

proc browseDay(planner: MatchPlanner; wish: var DayWish; seen: var HashSet[ClubId]): bool =
  ## Show the pages of a day. True if the player wants to see another one, whose date the wish has
  ## then, and false if they leave.
  let sorted = planner.listDay(wish.date)
  result = false
  if sorted.len == 0: return
  let parts = planner.game.splitDay(sorted)
  var page = planner.game.findPart(sorted, parts, wish)
  while true:
    let view = planner.viewPage(wish, parts, page)
    for match in view.part:
      for team in match.fixture.teams: seen.incl team
    planner.display.show(dayPage(planner.display.lettering, planner.game, view))
    while true: # until a button leads somewhere
      let number = planner.display.ask
      case number
      of doneTarget: return
      of ord(earlierDate), ord(laterDate):
        let direction = if number == ord(laterDate): forward else: backward
        let date = planner.findOtherDate(wish, direction)
        if date.isSome:
          wish.date = date.get
          return true
      of ord(previousPage), ord(nextPage):
        let step = if number == ord(nextPage): 1 else: -1
        let next = planner.display.turnPage(page + 1, parts.len, step) - 1
        if next != page:
          page = next
          break
      else:
        planner.follow(number, view.part)
        break

proc showDay*(planner: MatchPlanner; wish: DayWish; seen: var HashSet[ClubId]) =
  ## Show the matches of a day, and of others if the player goes there. The teams that were on a
  ## page are added to those already seen.
  var current = wish
  while planner.browseDay(current, seen): discard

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

const mostCancelled = 10 ## friendly matches of a team that are counted

func pageCount(page: TeamPage): int = page.days.len.countPages(daysPerPage)

proc listDays(page: var TeamPage; planner: MatchPlanner) =
  ## Find all days to show, and begin where the season is now.
  page.days.setLen(0)
  let today = planner.game.today.get
  var current = none(int)
  var date = seasonStart.dateIn(planner.game.season)
  while true:
    let fixtures = planner.fixturesOn(date, some(page.team))
    if fixtures.len > 0 or page.kind == wholeSeason:
      let fixture = if fixtures.len > 0: some(fixtures[0]) else: none(Fixture)
      if date == today or current.isNone and fixture.isSome and not fixture.get.isPlayed:
        current = some(page.days.len)
      page.days.add TeamDay(date: date, fixture: fixture)
    if date.isEndOfSeason: break
    date = date.dayAfter
  page.page = if current.isSome: current.get div daysPerPage else: page.pageCount - 1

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

proc showPage(page: var TeamPage; planner: MatchPlanner) =
  let first = page.page * daysPerPage
  let shown = first ..< min(first + daysPerPage, page.days.len)
  page.isCancelling = false
  for i in shown:
    if page.days[i].fixture.isNone: page.days[i].use = planner.findUse(page, page.days[i].date)
  planner.display.show(teamFixturesPage(planner.display.lettering, planner.game, TeamView(
    team: page.team, kind: page.kind, opponent: page.opponent,
    isManaged: planner.game.isLedByHuman(page.team), days: page.days[shown],
    page: page.page + 1, pageCount: page.pageCount)))

proc switchCancelling(page: var TeamPage; planner: MatchPlanner): TeamStep =
  ## Let clicks call off matches, or no longer.
  page.isCancelling = not page.isCancelling
  planner.display.change(cancelButtonAlone(planner.display.lettering, page.isCancelling))
  planner.display.letClubsOpen(not page.isCancelling)
  wait

proc callOff(page: var TeamPage; planner: MatchPlanner; fixture: Fixture): TeamStep =
  ## Cancel a match, if it is a friendly one and the player is sure.
  let title = tr"Cancel Fixture"
  let team = page.team
  if fixture.competition notin planner.game.friendlies:
    planner.display.tell(Message(team: team, title: title,
                                 text: tr"You are only allowed to cancel friendly matches."))
    return showAgain
  let opponent = planner.game.clubs[fixture.teams[fixture.otherSide(team)]].englishLongName
  if not planner.display.confirm(Message(team: team, title: title,
      text: tr("Cancel the friendly match against {opponent} on {day} ?", opponent = opponent,
               day = fixture.date.weekday.describeLong(fixture.date)))):
    return showAgain
  planner.world.calendar.remove(fixture.date, fixture.place)
  template count: untyped = planner.game.clubs[team].cancelledFriendlies
  if count < mostCancelled: inc count
  page.opponent = none(ClubId)
  listAgain

proc arrangeFriendly(page: var TeamPage; planner: MatchPlanner; date: Date): TeamStep =
  ## Agree on a match with the chosen opponent. Somebody who manages it is asked, too.
  let (team, opponent) = (page.team, page.opponent.get)
  let (name, day) = (planner.game.clubs[opponent].englishLongName,
                     date.weekday.describeLong(date))
  let question = if page.isHome: tr("Arrange a home friendly match with {opponent} on {day} ?",
                                    opponent = name, day = day)
                 else: tr("Arrange an away friendly match with {opponent} on {day} ?",
                          opponent = name, day = day)
  if not planner.display.confirm(Message(team: team, title: tr"Arrange Friendly", text: question)):
    return showAgain
  if planner.game.isLedByHuman(opponent) and not planner.display.confirm(Message(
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

proc turnPage(page: var TeamPage; display: Display; step: int): TeamStep =
  let next = display.turnPage(page.page + 1, page.pageCount, step) - 1
  if next == page.page: return wait
  page.page = next
  showAgain

proc followDay(page: var TeamPage; planner: MatchPlanner; number: int): TeamStep =
  ## Do what a click on one of the days asks for.
  template isIn(first: TeamTarget): bool = number in ord(first) ..< ord(first) + daysPerPage
  template day(first: TeamTarget): TeamDay =
    page.days[page.page * daysPerPage + number - ord(first)]
  if isIn(opponentName) and page.isCancelling:
    return page.callOff(planner, day(opponentName).fixture.get)
  if isIn(matchReport) and not page.isCancelling:
    planner.openReport(day(matchReport).fixture.get)
  elif isIn(offeredMatch) and not page.isCancelling:
    return page.arrangeFriendly(planner, day(offeredMatch).date)
  showAgain

proc follow(page: var TeamPage; planner: MatchPlanner; number: int): TeamStep =
  case number
  of doneTarget: leave
  of ord(printButton):
    planner.display.tell(noPrinter())
    showAgain
  of ord(homeButton), ord(awayButton):
    page.chooseOpponent(planner, isHome = number == ord(homeButton))
  of ord(cancelButton): page.switchCancelling(planner)
  of ord(playedDaysButton), ord(wholeSeasonButton):
    let kind = CalendarView.clicked(number, ord(playedDaysButton))
    if kind == page.kind: return wait
    page.kind = kind
    page.opponent = none(ClubId)
    listAgain
  of ord(previousScreen): page.turnPage(planner.display, -1)
  of ord(nextScreen): page.turnPage(planner.display, 1)
  else: page.followDay(planner, number)

proc showTeamFixtures*(planner: MatchPlanner; team: ClubId) =
  ## Show the matches of a team until the player leaves.
  var page = TeamPage(team: team)
  var step = listAgain
  while step != leave:
    if step in {showAgain, listAgain}:
      if step == listAgain: page.listDays(planner)
      page.showPage(planner)
    step = page.follow(planner, planner.display.ask)
