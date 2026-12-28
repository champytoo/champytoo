## The matches of a day in a world, against those of the original: the same results, reports,
## tables, news and luck.

import std/[options, os]
import known_runs, match_offices, new_worlds, states, suites, world_days
import host/[computer, hosted_world, live_game]
import mode/football_year
import offices/own_year_office
import original_saves/[addresses, original_memory]
import sim/contests except Player
import sim/squads
import world/[guests, soundness]
import world/worlds except Player
from player import computer

const
  startSeasonAt = 0x46B38'u32
  playTodayAt = 0x31EE0'u32

proc varyTrials(memory: OriginalMemory) =
  ## Let managers have some matches left to prove themselves, or more than the original can count.
  const trials = [-128, -5, 0, 1]
  let game = memory.readGame
  for id, club in game.clubs:
    var varied = club
    varied.matchesToProve = trials[int(id) mod trials.len]
    memory.writeClub(id, varied)

proc leaveShirts(memory: OriginalMemory) =
  ## Let each team have its last shirts from an earlier match with many substitutes. In most
  ## competitions nobody can wear them.
  const first = shirtCount - 2
  let game = memory.readGame
  for id, club in game.clubs:
    var varied = club
    for shirt in first .. shirtCount: varied.shirts[shirt].wearer = club.squad[shirt - first]
    memory.writeClub(id, varied)

proc compareDays(path: string; daysOfMonth: seq[int]; hasDraws = false;
                 prepare: proc (memory: OriginalMemory) = varyTrials) =
  ## Play the matches of some days of a month and order the tables, or let the competitions go on
  ## in the morning too.
  let days = newWorldDays(path, prepare)
  let own = days.newMatchOffice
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

proc compareUnheldMatch() =
  ## Let everybody be injured in both teams of a match, so that it cannot be held.
  const (day, injury) = (28, 30)
  let days = newWorldDays(seasonFolder / "1998-02")
  days.goTo(day)
  let fixture = days.world.calendar.fixturesOn(days.world.game.today.get)[0]
  days.vary(proc (memory: OriginalMemory) =
    let game = memory.readGame
    for team in fixture.teams:
      for member in game.clubs[team].squadPlayers:
        var player = game.players[member]
        player.daysInjured = injury
        memory.writePlayer(member, player))
  days.prepareNotes
  let own = days.newMatchOffice
  days.compareStep("the matches with one that is not held", proc () =
    discard days.hosted.call(playMatchesAt, noRegisters)
    days.sendGuestsAway,
    proc () = own.perform(matchesArePlayed))
  for played in days.world.calendar.fixturesOn(fixture.date):
    if played.teams == fixture.teams: check played.report.isNone
  check days.world.filledTeams.len == 0
  days.close

proc compareNewGame(leagues: set[Country]; count: int) =
  ## Let the first days of a new game go by, but only with what is about matches.
  let days = newWorldDays(NewGame(leagues: leagues, luck: usualLuck))
  let own = days.newMatchOffice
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
  ""

suite "the matches of a world":
  comparedTest "are those of the original when nobody plays":
    compareDays(seasonFolder / "1998-02", @[28])
    compareDays(seasonFolder / "1998-04", @[1, 12])

  comparedTest "are those of the original in other countries, with finals and a tournament":
    for (leagues, month, days) in [({france, italy, spain}, "1998-05", @[4]),
                                   ({netherlands, belgium, portugal}, "1998-05", @[17]),
                                   ({england, scotland, germany}, "2000-06", @[16, 17])]:
      let path = leagues.seasonsFolder / month
      if fileExists(path): compareDays(path, days)

  comparedTest "are those of the original when teams are paid for the next round":
    let path = seasonsFolder({england, scotland, germany}) / "1997-12"
    if fileExists(path): compareDays(path, @[9, 10], hasDraws = true)

  comparedTest "are those of the original when some play for a club and their country on one day":
    let path = seasonsFolder({england, scotland, germany}) / "1997-12"
    if fileExists(path): compareDays(path, @[13], prepare = leaveShirts)

  comparedTest "are those of the original up to the final of a tournament":
    let path = seasonsFolder({france, italy, spain}) / "1998-07"
    if fileExists(path): compareDays(path, @[2, 3, 4, 5, 7, 8, 9, 11, 12], hasDraws = true)

  comparedTest "are those of the original when the world has created its own game":
    compareNewGame({scotland, germany, france}, 16)

  comparedTest "are those of the original when a team has too few players":
    compareUnheldMatch()

  test "each have their own report":
    check restoreFrom(seasonFolder / "1998-02").computer.readWorld.findWrongReport == ""
