## The course of the days against the original's main routine.

import std/[hashes, options, os, sequtils, strutils]
import mode/football_year except Player
import original_saves/[addresses, award_reader, original_memory]
import sim/team_names
import host/[competition_days_bridge, computer, graphics_card, live_facts, live_game, processor,
             stand_ins]
import leagues, match_days, pairs, player, states, suites, walks, years

const
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  lastSavedAt = [0xA44974'u32.listed, 0xA44968'u32.listed, 0xA44967'u32.listed]
  competitionsGoOnAt = 0x31EE0'u32
  settleMatch = 0x2401C'u32
  giveAwards = 0x280AC'u32 ## of the year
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

proc listCompetitions(computer: Computer): seq[Note] =
  ## Which routines the day of the competitions calls.
  var called: seq[Note]
  let calls = addr called
  proc noteCall(start: Address) =
    computer.standInFor(start, proc (computer: Computer; registers: Registers): int32 =
      result = 0
      calls[].add Note(what: "competition " & $calls[].len, result: start.toHex))
  for routine in competitionRoutines: noteCall(routine.start)
  computer.call(competitionsGoOnAt, noRegisters)
  called

proc notePages(player: Player): ref seq[Hash] =
  ## What the page looks like whenever a match is settled, but for the pointer of the mouse.
  let pages = new seq[Hash]
  player.computer.addStep(settleMatch, proc (computer: Computer) =
    pages[].add hash(computer.memory.readBytes(pageAt, sizeof(Picture))))
  pages

suite "the course of the days":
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

  test "calls the competitions one after the other":
    let path = seasonFolder / "1997-09"
    let pair = Pair(original: restoreFrom(path, originalOnly),
                    port: restoreFrom(path, originalOnly))
    pair.port.computer.runCompetitions
    for leagues in [{low(Country) .. high(Country)}, {england, italy}, {portugal}, {}]:
      pair.doBoth(proc (computer: Computer): seq[Note] =
        computer.memory.writePlayedLeagues(leagues)
        result = computer.listCompetitions
        check result.len > 0)
    pair.compareEverything

  test "is the original's at the end of a month":
    let pair = newPair(seasonFolder / "1997-09", proc (memory: OriginalMemory) =
      memory.write(todayAt[0], 30'u8)
      memory.appoint(chelsea, 0))
    let pages = [pair.original.notePages, pair.port.notePages]
    pair.goThroughDays(clicks = 12)
    check pages[0][].len > 0 and pages[0][] == pages[1][]
    pair.compareLeagues(scratch = timesOfDay & awardScratch)

  test "stops after a quiet week, and saves a game that was not saved for long":
    let pair = newPair(seasonFolder / "1998-07", proc (memory: OriginalMemory) =
      memory.leadArsenal
      for i, part in [10'u8, 6, 98]: memory.write(lastSavedAt[i], part))
    pair.goToDay(date(12, 7, 1998))
    pair.compareLeagues(scratch = timesOfDay & awardScratch)

  test "stops ten days before a match of a country":
    let pair = newPair(seasonFolder / "1997-09", proc (memory: OriginalMemory) =
      memory.write(todayAt[0], 30'u8)
      memory.appoint(memory.readGame.findTeam("England").get, 0))
    pair.goToDay(date(2, 10, 1997))
    pair.compareLeagues(scratch = timesOfDay & awardScratch)

  test "ends for good after about thirty years":
    let pair = newPair(findSeasonEnd().get, proc (memory: OriginalMemory) =
      memory.leadArsenal
      memory.write(todayAt[2], uint8(lastYear - firstYear)))
    for player in [pair.original, pair.port]: # Nobody is young then, and the original stops.
      player.computer.standInFor(giveAwards, proc (computer: Computer; registers: Registers):
                                                  int32 = 0)
    pair.goThroughDays(clicks = 5)
    for player in [pair.original, pair.port]:
      check player.pressLast(doneControl).reason == exited
