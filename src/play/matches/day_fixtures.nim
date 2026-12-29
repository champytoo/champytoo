## Let the player look at the matches of a day.

import std/[options, sets]
import ../../sim/competitions/[competition_ranks, fixture_order]
import ../../ui/[bars, day_fixtures, display, languages, round_names, wording]
import match_planner

type
  DayWish* = object
    ## What somebody wants to see.
    date*: Date
    team*: Option[ClubId] ## the page with this team comes first
    competition*: Option[CompetitionId] ## or the one with this competition
    canChangeDate*: bool
  Step = enum
    ## What comes after a click.
    showAgain, leave, changeDate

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

proc findOtherDate(planner: MatchPlanner; wish: DayWish; direction: Direction): Option[Date] =
  ## The next day, or the one before, with a match of the same team or competition.
  if wish.date.isEndOfSeason(direction): return
  let start = if direction == forward: wish.date.dayAfter else: wish.date.dayBefore
  let search = FixtureSearch(club: wish.team, competition: wish.competition)
  let found = search.findNext(start, direction, none(int), planner.game, planner.fixturesOn)
  if found.fixture.isSome: some(found.date) else: none(Date)

proc findDay*(planner: MatchPlanner; competition: CompetitionId; direction: Direction):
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
               seen: var HashSet[ClubId]): Step =
  ## Show the pages of a day until the player leaves or wants to see another one.
  let sorted = planner.sortDay(wish.date)
  result = leave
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
