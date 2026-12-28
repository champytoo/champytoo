## What the calendar has for the people who play, today and later.

import std/options
import competitions/fixtures
import calendar, games

const mostDaysAhead* = 50 ## that a search looks for how far away a match is

func findAhead(search: FixtureSearch; today: Date; mostDays: Option[int]; game: Game;
               fixturesOn: FixturesOn): Option[int] =
  ## The days until such a match, or none if there is none within so many.
  let found = search.findNext(today, forward, mostDays, game, fixturesOn)
  if found.fixture.isSome: some(found.days) else: none(int)

func hasSeasonMatchLeft*(game: Game; today: Date; fixturesOn: FixturesOn): bool =
  ## Is there any match from today on that is no friendly?
  FixtureSearch(isFriendly: some(false)).findAhead(today, none(int), game, fixturesOn).isSome

func countDaysToPersonsCountry*(game: Game; today: Date; fixturesOn: FixturesOn): Option[int] =
  ## The days until a national team plays that a person leads, or none if that is too far away.
  FixtureSearch(withNationalTeam: some(true), withHuman: some(true)).findAhead(
    today, some(mostDaysAhead), game, fixturesOn)

func hasPersonsMatch*(game: Game; date: Date; fixturesOn: FixturesOn): bool =
  ## Does a team play on a day that a person leads?
  FixtureSearch(withHuman: some(true)).findAhead(date, some(0), game, fixturesOn).isSome
