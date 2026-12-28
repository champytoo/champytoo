## The matches of a season, day by day. The calendar has room for one season, so it does not matter
## in which year a day is.

import std/options
import ../sim/[calendar, lists]
import ../sim/competitions/fixtures
import ../sim/matches/matches
export fixtures

type
  CalendarDay* = object
    fixtures*: seq[Fixture] ## each knows its place here
    uses*: array[mostCompetitions, LeagueUse] ## what the day is to each division
  Calendar* = object
    days*: array[1 .. 12, array[1 .. 31, CalendarDay]] ## by month

template at(calendar: Calendar; date: Date): untyped = calendar.days[date.month][date.day]

func fixturesOn*(calendar: Calendar; date: Date; club = none(ClubId)): seq[Fixture] =
  ## The matches of a day, all or those of one club.
  if club.isNone: return calendar.at(date).fixtures
  result = @[]
  for fixture in calendar.at(date).fixtures:
    if club.get in fixture.teams: result.add fixture

func isEmpty*(calendar: Calendar): bool =
  ## Is there no match, as before the first season has begun?
  for month in calendar.days:
    for day in month:
      if day.fixtures.len > 0: return false
  true

func useOf*(calendar: Calendar; date: Date; division: CompetitionId): LeagueUse =
  calendar.at(date).uses[int(division)]

func setUse*(calendar: var Calendar; date: Date; division: CompetitionId; use: LeagueUse) =
  calendar.at(date).uses[int(division)] = use

func number(day: var CalendarDay) =
  for place, fixture in day.fixtures.mpairs: fixture.place = place

func add*(calendar: var Calendar; fixture: Fixture) =
  ## Put a match behind the others of its day.
  calendar.at(fixture.date).fixtures.add fixture
  calendar.at(fixture.date).number

func change*(calendar: var Calendar; fixture: Fixture) =
  ## Keep what is new about a match that stays on its day.
  calendar.at(fixture.date).fixtures[fixture.place] = fixture

func remove*(calendar: var Calendar; date: Date; place: int) =
  ## Take a match off its day. The last one takes its place.
  calendar.at(date).fixtures.del place
  calendar.at(date).number

func order*(calendar: var Calendar; date: Date; order: seq[int]) =
  ## Give the matches of a day another order: first the one that is at the first of these places.
  let before = calendar.at(date).fixtures
  for place, old in order: calendar.at(date).fixtures[place] = before[old]
  calendar.at(date).number
