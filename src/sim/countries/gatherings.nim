## When a country has to name its squad, and for which matches. Those that follow each other closely
## are for the same squad.

import ../[days_ahead, games]
import ../competitions/fixtures

type
  SquadTask* = enum
    ## What there is to do about a national squad today.
    leaveSquad ## the players are together, or it is too late to call up others
    replaceMissing ## others can still come for those who have withdrawn
    nameSquad
    waitForMatches ## they are too far away
    noMatches
  Gathering* = object
    task*: SquadTask
    fixtures*: seq[Fixture] ## the next match, and those that the same squad plays after it
    leastSquad*: int ## how many players have to be named
    days*: int ## about how many until the last of these matches

  Under21Match* = object
    ## The next one of the players under 21 of a country.
    isDue*: bool ## it is time to call them up
    date*: Date ## or the last day on which somebody looked for it

const
  mostBetween = 10 ## days between two matches for the same squad, and before the first one
  (firstToReplace, lastToReplace) = (3, 9) ## days before the match
  usualSquad = 18
  daysBeforeUnder21 = 1 .. 28
  firstDayOfSeason = (month: 7, day: 16) ## on which all of them are called up
  busyDays = 2
  seasonStart = (month: 8, day: 1) ## later matches are for another squad

func add(gathering: var Gathering; fixture: Fixture; days: int; game: Game) =
  gathering.fixtures.add fixture
  gathering.leastSquad = max(gathering.leastSquad,
                             game.competitions[fixture.competition].leastSquad)
  gathering.days += days

func chooseTask(daysToMatch: int; previous: FixtureFound): SquadTask =
  ## `previous` is the last match that was played, if any.
  let isTogether = previous.fixture.isSome and previous.days <= mostBetween
  if isTogether: leaveSquad
  elif daysToMatch == mostBetween: nameSquad
  elif daysToMatch in firstToReplace .. lastToReplace: replaceMissing
  else: leaveSquad

func findGathering*(game: Game; team: ClubId; fixturesOn: FixturesOn): Gathering =
  ## The next matches of a national team.
  let search = FixtureSearch(club: some(team))
  template find(start: Date; direction: Direction): FixtureFound = # a routine would copy the game
    search.findNext(start, direction, some(mostDaysAhead), game, fixturesOn)
  let today = game.today.get
  result = Gathering(task: noMatches, leastSquad: usualSquad)
  let next = find(today, forward)
  if next.fixture.isNone: return
  result.add next.fixture.get, next.days, game
  if next.days > mostBetween:
    result.task = waitForMatches
    return
  result.task = chooseTask(next.days, find(today, backward))
  var last = next
  while true:
    let start = last.date.dayAfter
    if (start.month, start.day) == seasonStart: return
    last = find(start, forward)
    if last.fixture.isNone or last.days >= mostBetween: return
    result.add last.fixture.get, last.days + 2, game

func findUnder21Match*(game: Game; team: ClubId; fixturesOn: FixturesOn): Under21Match =
  let search = FixtureSearch(club: some(team), competition: some(game.famous[under21Matches]))
  let today = game.today.get
  let found = search.findNext(today, forward, some(mostDaysAhead), game, fixturesOn)
  Under21Match(date: found.date,
               isDue: (today.month, today.day) == firstDayOfSeason or
                      found.fixture.isSome and found.days in daysBeforeUnder21)

func findClubMatch*(game: Game; club: ClubId; date: Date; fixturesOn: FixturesOn): FixtureFound =
  ## The next match of a club from a day on for which it needs its players.
  FixtureSearch(club: some(club), withNationalTeam: some(false), isFriendly: some(false)).findNext(
    date, forward, some(mostDaysAhead), game, fixturesOn)

func isSoon*(match: FixtureFound): bool = match.fixture.isSome and match.days <= busyDays
