## What each kind of day brings, and when a season ends.
##
## Needs nothing of the original.

import std/sequtils
import sim/[football_year, games]
import suites

const
  ordinaryDay = @[competitionsGoOn, clubsLiveOn, playersLiveOn, boardsDecide, nextMatchesAreTold,
                  countriesNameSquads, clubsLookForPlayers, dayIsPlanned, matchesAreMoved,
                  matchesArePlayed, tablesAreOrdered, moreMatchesAreMoved, talksGoOn, dayEnds]
  englishYear = YearDay(leagues: {england}, hasPerson: true)
  lastPlan = DayPlan(endsSeason: true, endsYear: true, waitsForPlayer: true)

func listSteps(day: YearDay): seq[DayStep] =
  ## What such a day brings, if nothing changes meanwhile.
  result.add day.following(high(DayStep))
  while result[^1] != high(DayStep): result.add day.following(result[^1])

func on(day: YearDay; date, lastTurn: Date; plan = DayPlan()): YearDay =
  result = day
  (result.today, result.lastTurn, result.lastSaved, result.plan) = (date, lastTurn, date, plan)

func date(day, month, year: int): Date = Date(day: day, month: month, year: year)

suite "the plan of a day":
  test "has the steps of each kind of day":
    let (monday, before) = (date(3, 11, 1997), date(2, 11, 1997))
    check englishYear.on(monday, before).listSteps == ordinaryDay
    check englishYear.on(monday, before, DayPlan(waitsForPlayer: true)).listSteps.filterIt(
      it notin ordinaryDay) == @[menuOpens, squadsAreChecked, menuCloses]
    let lastOfMonth = englishYear.on(date(30, 11, 1997), before).listSteps
    check lastOfMonth.filterIt(it notin ordinaryDay) ==
      @[awardsOfMonthAreGiven, awardsOfMonthAreShown]
    check englishYear.on(date(30, 6, 1998), before).listSteps == ordinaryDay
    let seasonEnd = englishYear.on(date(15, 7, 1998), before, lastPlan).listSteps
    check seasonEnd.filterIt(it notin ordinaryDay) ==
      @[newYearIsSaved, menuOpens, squadsAreChecked, menuCloses, seasonIsSaved,
        awardsOfYearAreGiven, awardsOfYearAreShown, seasonEnds, booksAreClosed]
    check clubsLookForPlayers notin seasonEnd
    let seasonStart = englishYear.on(date(16, 7, 1998), before).listSteps
    check seasonStart[0] == newSeasonBegins and clubsLookForPlayers notin seasonStart

  test "waits for a summer tournament before the season ends":
    func ends(day, month, year: int): bool =
      let date = date(day, month, year)
      englishYear.on(date, date).planDay(Outlook(hasMatches: false)).endsSeason
    check ends(1, 6, 1997)
    check not ends(1, 6, 1998) and not ends(14, 7, 1998) and ends(15, 7, 1998)
