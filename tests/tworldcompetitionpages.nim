## The pages about competitions, their matches and their tables, and the calendar of a team, where
## friendly matches are arranged: from a world, against the original's.

import std/[options, os]
import competition_visits, filled_tables, fixture_walks, known_runs, other_seasons, pairs, states,
    suites
import play/doors
import play/matches/day_fixtures
import original_saves/original_memory
import sim/games except Player
import ui/competition_info
import world_days

const (playedDay, firstReport) = (Date(year: 1998, month: 1, day: 31), 50)

suite "the pages of a world about competitions":
  comparedTest "tell all there is to know about each":
    let visit = newVisit(seasonFolder / "1998-03", proc (memory: OriginalMemory) =
      memory.employ("Arsenal", "Man Utd"))
    var seen: set[CompetitionTopic]
    for id in visit.game.competitions.ids: seen = seen + visit.readAbout(id)
    check seen == {CompetitionTopic.low .. CompetitionTopic.high}
    check visit.doors.openCompetitions == 0
    visit.days.close

  comparedTest "tell it at the beginning and the end of a season, and with three countries":
    for path in [seasonFolder / "1997-08", seasonFolder / "1998-07",
                 {france, italy, spain}.seasonsFolder / "1998-05",
                 {netherlands, belgium, portugal}.seasonsFolder / "1998-06"]:
      if not fileExists(path): continue
      let visit = newVisit(path)
      for name in [worldCup, europeanQualifiers, uefaCup, championsLeague, faCup, dutchPlayoffs,
                   italianCup]:
        discard visit.readAbout(visit.game.famous[name])
      visit.days.close

  comparedTest "show the tables of leagues and groups":
    let visit = newVisit(severalManagers.makePath, fillTables)
    for league in visit.game.leagues:
      if not league.isPlayed: continue
      for division in league.divisions: visit.openTable(division, none(ClubId))
      let last = league.divisions[^1]
      for line in [0, 12]:
        visit.openTable(last, some(visit.days.world.campaigns[last].tables[0].lines[line].club))
    for stage in visit.game.listGroupStages: visit.openTable(stage, none(ClubId))
    visit.days.close

  comparedTest "show the matches of a day, with reports":
    let visit = newVisit(seasonFolder / "1998-02", proc (memory: OriginalMemory) =
      memory.employ("Arsenal", "Man Utd"))
    let premier = visit.game.famous[englishPremier]
    visit.openDay(DayWish(date: playedDay, competition: some(premier)), proc (pages: Pair) =
      pages.readReports(firstReport, "a day")
      pages.lookAtDays("a day"))
    for (day, month, name) in [(18, 4, "Arsenal"), (28, 3, "Newcastle"), (22, 4, "England")]:
      let team = visit.game.findTeam(name)
      visit.openDay(DayWish(date: Date(year: 1998, month: month, day: day), team: some(team),
                            canChangeDate: true),
                    proc (pages: Pair) = pages.wantSome(name))
    visit.days.close

  comparedTest "show the matches of teams":
    let visit = newVisit(seasonFolder / "1998-02")
    for name in ["Arsenal", "England", "Barnsley", "Barcelona", "Wales"]:
      visit.openMatches(name, proc (pages: Pair) =
        for number in [nextDays, previousDays, previousDays, seasonButton, seasonButton,
                       nextDays, previousDays]:
          pages.press(number, name & ", " & $number)
        pages.press(playedButton, name)
        pages.readReports(matchReport, name))
    visit.days.close

  comparedTest "let people arrange friendly matches and call them off":
    let visit = newVisit(severalManagers.makePath)
    let offers = new int
    visit.openMatches(arsenal, proc (pages: Pair) =
      var chance = visit.chance
      pages.press(seasonButton, "the season")
      for number in 1 .. 24:
        if pages.arrange(chance, number): inc offers[]
      for number in 1 .. 20: pages.callOff(chance, number)
      pages.press(cancelButton, "cancel")
      pages.press(cancelButton, "cancel no more"))
    check offers[] >= 5
    check visit.game.clubs[visit.game.findTeam(arsenal)].cancelledFriendlies > 1
    visit.days.close

  comparedTest "tell when the next match is":
    let visit = newVisit(severalManagers.makePath, forgetAnnouncements)
    var told = 0
    # Backward, so that each match is told of on the last day that it can be.
    for ahead in countdown(36, 0):
      visit.days.goTo(seasonStart.dateIn(1997).daysLater(ahead))
      told += visit.tellNextMatches
    check told > 1
    visit.days.close

  comparedTest "show the rules of the matches of each round":
    let visit = newVisit(mainMenu.makePath)
    for id, competition in visit.game.competitions:
      for number in 0 .. max(competition.rounds.high, 0):
        if competition.kind == league and number > 1: break # all others are the same
        visit.showRules(id, number)
    visit.days.close
