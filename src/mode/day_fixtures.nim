## Let the player look at the matches of a day.

import std/[options, sets]
import ../sim/[competition_ranks, fixture_order]
import ../ui/[bars, day_fixtures, display, round_names, wording]
import fixture_office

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

proc sortDay*(office: FixtureOffice; date: Date): seq[Fixture] =
  ## Put the matches of a day in order, and return them.
  let fixtures = office.fixturesOn(date, none(ClubId))
  for fixture in fixtures: office.refresh(fixture.teams)
  let findGroup = proc (team: ClubId; competition: CompetitionId): Option[int] {.gcsafe.} =
    let place = office.findPlace(team, competition)
    if place.isSome: some(place.get.group) else: none(int)
  office.orderFixtures(date, office.game.sortFixtures(fixtures, findGroup))
  office.fixturesOn(date, none(ClubId))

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

proc describePlace(office: FixtureOffice; fixture: Fixture; team: ClubId): string =
  ## What says how good a team is: its place in a league, or its group or its division in a cup.
  let id = fixture.competition
  template competition: untyped = office.game.competitions[id]
  template club: untyped = office.game.clubs[team]
  let place = office.findPlace(team, id)
  if competition.kind == league: ordinal(if place.isSome: place.get.place + 1 else: 0)
  elif office.game.isInTable(id, fixture.round):
    if place.isSome: competition.groupNames.nameGroup(place.get.group) else: ""
  elif competition.kind == domesticCup and club.division.isSome:
    office.game.competitions[club.division.get].code
  else: ""

proc listMatch(office: FixtureOffice; fixture: Fixture): ListedMatch =
  result.fixture = fixture
  office.refreshWithNations(fixture.teams)
  for side, team in fixture.teams:
    result.marks[side] = office.describePlace(fixture, team)
  if office.game.round(fixture.competition, fixture.round).leg == secondLeg:
    result.firstLeg = some(office.game.findFirstLeg(fixture, office.fixturesOn))

proc findOtherDate(office: FixtureOffice; wish: DayWish; direction: Direction): Option[Date] =
  ## The next day, or the one before, with a match of the same team or competition.
  if wish.date.isEndOfSeason(direction): return
  let start = if direction == forward: wish.date.dayAfter else: wish.date.dayBefore
  let search = FixtureSearch(club: wish.team, competition: wish.competition)
  let found = search.findNext(start, direction, none(int), office.game, office.fixturesOn)
  if found.fixture.isSome: some(found.date) else: none(Date)

proc findDay*(office: FixtureOffice; competition: CompetitionId; direction: Direction):
             Option[Date] =
  ## The next day with a match of a competition from today on, or the last one before today.
  let today = office.game.today.get
  let start = if direction == forward: today else: today.dayBefore
  if start.isEndOfSeason(forward) and direction == backward: return
  let search = FixtureSearch(competition: some(competition))
  let found = search.findNext(start, direction, none(int), office.game, office.fixturesOn)
  if found.fixture.isSome: some(found.date) else: none(Date)

proc openReport*(office: FixtureOffice; display: Display; fixture: Fixture) =
  ## Show how a match went, if anybody wrote it down.
  if fixture.report.isSome: office.showReport(fixture.report.get)
  else: display.tell(Message(competition: some(fixture.competition),
                             text: "No stats available for this match", isLine: true))

proc follow(office: FixtureOffice; display: Display; number: int; fixtures: seq[ListedMatch]) =
  ## Do what a click on one of the matches asks for.
  template isIn(first: DayTarget): bool = number in ord(first) ..< ord(first) + targetsOfKind
  if number == ord(viewTable): office.showTable(fixtures[0].fixture.competition)
  elif isIn(toBeShown):
    var fixture = fixtures.findRow(office.game, number - ord(toBeShown)).fixture
    fixture.isToBeShown = not fixture.isToBeShown
    office.changeFixture(fixture)
  elif isIn(report):
    office.openReport(display, fixtures.findRow(office.game, number - ord(report)).fixture)

proc browseDay(office: FixtureOffice; display: Display; wish: var DayWish;
               seen: var HashSet[ClubId]): Step =
  ## Show the pages of a day until the player leaves or wants to see another one.
  let sorted = office.sortDay(wish.date)
  result = leave
  if sorted.len == 0: return
  let parts = office.game.splitDay(sorted)
  var page = office.game.findPart(sorted, parts, wish)
  while true:
    let all = office.fixturesOn(wish.date, none(ClubId))
    let fixtures = all[parts[page]]
    var view = DayView(date: wish.date, page: page + 1, pageCount: parts.len,
                       rows: office.game.countRoom(fixtures, last = all[parts[^1]]),
                       buttons: if wish.canChangeDate: dateButtons else: tableButton)
    for fixture in fixtures:
      view.part.add office.listMatch(fixture)
      for team in fixture.teams: seen.incl team
    display.show(dayPage(display.lettering, office.game, view))
    var isWaiting = true
    while isWaiting:
      isWaiting = false
      let number = display.ask
      case number
      of doneTarget: return
      of ord(earlierDate), ord(laterDate):
        let direction = if number == ord(laterDate): forward else: backward
        let date = office.findOtherDate(wish, direction)
        if date.isSome:
          wish.date = date.get
          return changeDate
        isWaiting = true
      of ord(previousPage), ord(nextPage):
        let next = if number == ord(nextPage): page + 1 else: page - 1
        if next in parts.low .. parts.high: page = next
        else: isWaiting = true
      else: office.follow(display, number, view.part)
    office.lookAgain
    discard office.sortDay(wish.date)

proc showDay*(office: FixtureOffice; display: Display; wish: DayWish; seen: var HashSet[ClubId]) =
  ## Show the matches of a day, and of others if the player goes there. The teams that were on a
  ## page are added to those already seen.
  var current = wish
  while office.browseDay(display, current, seen) == changeDate: discard
