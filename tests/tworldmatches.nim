## The matches of a day in a world, against those of the hosted game: the same results, reports,
## tables, news and luck.

import std/[options, os]
import new_games, pairs, states, suites, world_days
import host/[computer, fixes, hosted_world, layout, live_random, season_start_bridge]
import io/official_files
import mode/[football_year, game_shelf]
import offices/[own_backstage, own_match_day, own_people, own_year_office]
import sim/contests
import world/[creation, guests, soundness, worlds]
from player import close, computer, gameFolder, newFolder

const
  (playMatchesAt, orderTablesAt) = (0x53290'u32, 0x6A028'u32)
  playTodayAt = 0x31EE0'u32
  allOldMistakes = {low(OldMistake) .. high(OldMistake)}

proc newOffice(days: WorldDays): OwnYearOffice =
  let (world, display, doors) = (days.world, days.display, days.newPhotoDoors)
  let backstage = world.newBackstage(display, doors)
  backstage.mistakes = allOldMistakes
  let day = world.newMatchDay(display, backstage, doors, mistakes = allOldMistakes,
                              callsLateCupTied = true)
  newPeople(world, display).newYearOffice(doors, day)

proc compareDays(path: string; daysOfMonth: seq[int]; hasDraws = false) =
  ## Play the matches of some days of a month and order the tables, or let the competitions go on
  ## in the morning too.
  let days = newWorldDays(path)
  days.prepareMatches
  let own = days.newOffice
  var matches = 0
  for day in daysOfMonth:
    days.goTo(day)
    days.prepareNotes
    let today = $days.world.game.today.get
    checkpoint today
    if hasDraws:
      days.compareStep("the competitions on " & today, playTodayAt,
                       proc () = own.perform(competitionsGoOn))
    matches += days.world.calendar.fixturesOn(days.world.game.today.get).len
    days.compareStep("the matches of " & today, playMatchesAt,
                     proc () = own.perform(matchesArePlayed))
    days.compareStep("the tables of " & today, orderTablesAt,
                     proc () = own.perform(tablesAreOrdered))
  check matches > 0
  days.close

proc createDays(leagues: set[Country]): WorldDays =
  ## A new game, created in the hosted game and beside it by a world alone.
  let pair = newStartingPair()
  let luck = pair.port.computer.memory.readRandom
  check pair.findDifferenceInLoading(leagues, last = loadCommentary) == ""
  pair.port.begin(pageBugs)
  let path = newFolder() / "begun"
  pair.port.save(path)
  pair.close
  newWorldDays(path, created = create(NewWorld(
    leagues: leagues, random: luck, readOfficial: openOfficial(gameFolder),
    mistakes: allMistakes)))

proc compareNewGame(leagues: set[Country]; count: int) =
  ## Let the first days of a new game go by, but only with what is about matches.
  let days = createDays(leagues)
  days.prepareMatches
  let own = days.newOffice
  let first = days.world.game.today.get
  var (date, matches) = (first, 0)
  proc compare(step: DayStep; listing: Address) =
    days.compareStep($step & " on " & $date, listing, proc () = own.perform(step))
  for number in 1 .. count:
    days.goTo(date)
    days.prepareNotes
    checkpoint $date
    if date == first: compare newSeasonBegins, startSeasonAt
    compare competitionsGoOn, playTodayAt
    matches += days.world.calendar.fixturesOn(date).len
    compare matchesArePlayed, playMatchesAt
    compare tablesAreOrdered, orderTablesAt
    date = date.dayAfter
  check matches > 0
  days.world.forgetGuests
  check days.world.findFault == ""
  days.close

func findWrongReport(world: World): string =
  ## A match whose report is about another one, or "".
  for month in world.calendar.days:
    for day in month:
      for fixture in day.fixtures:
        if fixture.report.isNone: continue
        for side, team in world.reports[fixture.report.get - 1].match.teams:
          if team.club != some(fixture.teams[side]): return $fixture

suite "the matches of a world":
  test "are those of the hosted game when nobody plays":
    compareDays(seasonFolder / "1998-02", @[28])
    compareDays(seasonFolder / "1998-04", @[1, 12])

  test "are those of the hosted game in other countries, with finals and a tournament":
    for (leagues, month, days) in [({france, italy, spain}, "1998-05", @[4]),
                                   ({netherlands, belgium, portugal}, "1998-05", @[17]),
                                   ({england, scotland, germany}, "2000-06", @[16, 17])]:
      let path = leagues.seasonsFolder / month
      if fileExists(path): compareDays(path, days)

  test "are those of the hosted game when teams are paid for the next round":
    let path = seasonsFolder({england, scotland, germany}) / "1997-12"
    if fileExists(path): compareDays(path, @[9, 10], hasDraws = true)

  test "are those of the hosted game up to the final of a tournament":
    let path = seasonsFolder({france, italy, spain}) / "1998-07"
    if fileExists(path): compareDays(path, @[2, 3, 4, 5, 7, 8, 9, 11, 12], hasDraws = true)

  test "are those of the hosted game when the world has created its own game":
    compareNewGame({scotland, germany, france}, 16)

  test "each have their own report":
    check restoreFrom(seasonFolder / "1998-02").computer.readWorld.findWrongReport == ""
