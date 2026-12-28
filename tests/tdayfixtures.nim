## The page of the matches of a day: pictures, controls and answers have to be the original's.

import std/[os, sequtils]
import host/[fixture_pages_bridge, live_fixtures, page_display, processor]
import original_saves/[game_reader, original_memory]
import sim/[fixtures, friendlies, games]
import ui/[day_fixtures, display, page]
import fixture_pairs, fixture_walks, pairs, player, states, suites

const
  (viewTableButton, earlierDate, laterDate) = (2, 3, 4)
  (toBeShown, report) = (30, 50) ## the first control of these kinds
  months = ["1997-08", "1998-02", "1998-05"]
  daysOfSeason = 364
  daysBetween = 6 ## those that are looked at

func yearOf(month: int): int = (if month > 6: 1997 else: 1998)

proc showSome(memory: OriginalMemory; date: Date) =
  ## Let the player want to see some of the matches of a day. Two of each small round are not at
  ## home, which needs more rows, if no page is so full that the original has no room for them.
  const (fewMatches, fullPage) = (6, 11)
  let all = memory.readFixtures(date)
  func roundOf(fixture: Fixture): seq[Fixture] =
    all.filterIt((it.competition, it.round) == (fixture.competition, fixture.round))
  let hasRoom = all.allIt(it.roundOf.len < fullPage)
  for i, fixture in all:
    let round = fixture.roundOf
    var shown = fixture
    if i mod 5 == 0: shown.isToBeShown = true
    if hasRoom and round.len <= fewMatches and round.find(fixture) < 2:
      shown.ground = shown.teams[awaySide]
    memory.changeFixture(shown)

suite "the matches of a day":
  for month in months:
    test "show the matches of a day from " & month:
      if fileExists(seasonFolder / month):
        let pair = newFixturePair(seasonFolder / month)
        let memory = pair.original.computer.memory
        let game = memory.readGame
        var date = Date(day: 16, month: 7, year: game.season)
        for number in 1 .. daysOfSeason:
          let count = memory.countFixtures(date)
          if count > 0 and number mod daysBetween == 0:
            let fixture = memory.readFixtures(date)[count div 2]
            let where = $date
            for player in [pair.original, pair.port]: player.computer.memory.showSome(date)
            if pair.openDay(date, team = int(fixture.teams[awaySide])):
              for i in 1 .. 2:
                for button in [nextDayPage, previousDayPage]: pair.press(button, where)
              let choices = pair.pickControls(toBeShown)
              for number in choices[0 .. min(1, choices.high)]:
                pair.press(number, where & " to be shown")
              pair.finish(where)
          date = date.dayAfter
        pair.compareEverything
      else: skip()

  test "lead from the matches of a day to reports, tables and other days":
    if fileExists(seasonFolder / months[1]):
      let pair = newFixturePair(seasonFolder / months[1])
      let game = pair.original.computer.memory.readGame
      for (day, month, team) in [(9, 8, "Arsenal"), (1, 10, "Newcastle"), (6, 12, "Barnsley")]:
        let date = Date(day: day, month: month, year: game.season)
        let id = int(game.findTeam(team))
        if pair.openDay(date, team = id, canChangeDate = true):
          for button in [laterDate, laterDate, earlierDate, earlierDate, earlierDate, earlierDate]:
            pair.press(button, $date & " other dates of " & team)
          pair.finish($date & " of " & team)
        if pair.openDay(date, competition = int(game.famous[englishPremier]), canChangeDate = true):
          for button in [laterDate, earlierDate]: pair.press(button, $date & " other dates")
          pair.finish($date)
        if pair.openDay(date, team = id):
          pair.readReports(report, $date)
          if pair.original.has(viewTableButton):
            pair.press(viewTableButton, $date & " table")
            pair.press(doneControl, $date & " after table")
          pair.finish($date)
      pair.compareEverything
    else: skip()

  test "show the results of a day that matter to somebody who plays":
    if fileExists(seasonFolder / months[^1]):
      let pair = newFixturePair(seasonFolder / months[^1])
      for player in [pair.original, pair.port]: player.computer.memory.employ(arsenal, "Barnsley")
      var shown = 0
      for (day, month) in [(9, 8), (13, 8), (27, 9), (22, 10), (3, 1), (29, 3), (5, 4), (22, 4)]:
        for player in [pair.original, pair.port]:
          player.computer.memory.goTo(day, month)
          player.computer.memory.showSome(Date(day: day, month: month, year: yearOf(month)))
        let where = "results of " & $day & "." & $month
        if pair.open(resultsAt, @[(eax, day), (edx, month)], @[], where):
          inc shown
          pair.press(nextDayPage, where)
          pair.finish(where)
      check shown > 4
      pair.compareEverything
    else: skip()

  test "say of friendly matches only that they are matches":
    # The original writes the last word of another list first, see `tests/original_alone.nim`.
    let pair = newFixturePair(severalManagers.makePath)
    let game = pair.port.computer.memory.readGame
    let teams = [game.findTeam("Arsenal"), game.findTeam("Barnsley")]
    let competition = game.findFriendlyCompetition(teams)
    let lettering = pair.port.computer.newHostDisplay.lettering
    # A game that is read has a round without a name there, one that the port made has none.
    for round in [0, game.competitions[competition].rounds.len]:
      let match = Fixture(competition: competition, round: round, teams: teams)
      var played = match
      played.isPlayed = true
      for (fixtures, line) in [(@[match], "Fixture"), (@[match, match], "Fixtures"),
                               (@[played], "Result"), (@[played, played], "Results")]:
        let page = lettering.dayPage(game, DayView(
          part: fixtures.mapIt(ListedMatch(fixture: it)), rows: 12, buttons: tableButton))
        check page.strokes.anyIt(it.kind == textStroke and it.text == line)
