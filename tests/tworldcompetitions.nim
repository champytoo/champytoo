## The pages about competitions, their tables and their matches, from a world against the
## original's.

import std/[options, os, sequtils]
import helpers/[competition_visits, known_runs, made_up_seasons, pairs, prepared_teams, states,
                suites, world_days]
import host/[computer, processor]
import original_saves/original_memory
import play/doors
import play/competitions/[match_results, organizer]
import play/matches/[arranging, fixtures]
import sim/[random, teams]
import sim/competitions/fixtures
import ui/competition_info
import sim/games except Player

# --- Pages ---
# The pages about competitions, their matches and their tables, and the calendar of a team, where
# friendly matches are arranged: from a world, against the original's.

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
    visit.openMatches(arsenalName, proc (pages: Pair) =
      var chance = visit.chance
      pages.press(seasonButton, "the season")
      for number in 1 .. 24:
        if pages.arrange(chance, number): inc offers[]
      for number in 1 .. 20: pages.callOff(chance, number)
      pages.press(cancelButton, "cancel")
      pages.press(cancelButton, "cancel no more"))
    check offers[] >= 5
    check visit.game.clubs[visit.game.findTeam(arsenalName)].cancelledFriendlies > 1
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

# --- Tables ---
# Tables of leagues that chance has filled in, close to the end of the season: a world says
# the same about them as the original, and does the same with the clubs.

const
  lateDay = Date(year: 1998, month: 5, day: 9)
  seasons = [
    (leagues: {france, italy, spain}, led: @["Juventus", "Barcelona", "Monaco"]),
    (leagues: {netherlands, belgium, portugal}, led: @["Ajax", "Genk", "Sporting Lisbon"]),
    (leagues: {england, scotland, germany}, led: @["Arsenal", "Celtic", "Dortmund"])]
  otherTables = 4 ## of which every second one is of the last day

suite "tables of leagues":
  comparedTest "bring people the same news before the end":
    for seed in 1 .. otherTables:
      let table = seed
      newMadeUpSeason(severalManagers.makePath, seed, prepare = proc (memory: OriginalMemory) =
        memory.setToday(lateDay)
        memory.fillIn(table, isOver = table mod 2 == 0)).settleTables

  for (leagues, led) in seasons:
    comparedTest "settle the same in the leagues of " & $leagues:
      let path = leagues.seasonsFolder / "1998-06"
      if fileExists(path):
        for seed in 1 .. otherTables:
          let (table, clubs) = (seed, led)
          newMadeUpSeason(path, seed, prepare = proc (memory: OriginalMemory) =
            memory.employ(clubs)
            memory.hearNews
            memory.fillIn(table, isOver = table mod 2 == 0)).settleTables
      else: skip()

# --- Arranging matches ---
# Matches that are arranged in a world and in the original: so many for a few teams that they get
# in each other's way. They have the same days and grounds, and people are told the same.

const
  arrangeAt = 0x411B8'u32
  reasonAt = 0x4F00000'u32 ## The original has nothing there.
  reasons = ["", "", "It is raining."]
  matches = 160
  fewTeams = 12
  lastMonth = 6 ## The original has wrong weekdays after the season, when there is no match.

type Teams = array[bool, seq[ClubId]] ## clubs, and countries

func oneOf[T](chance: var Random; choices: openArray[T]): T = choices[chance.below(choices.len)]

proc pickTeams(chance: var Random; game: Game; isNational: bool): seq[ClubId] =
  ## Some real teams, first those that people lead.
  result = if isNational: @[] else: toSeq(game.clubs.ids).filterIt(game.isLedByHuman(it))
  while result.len < fewTeams:
    let id = ClubId(chance.below(game.clubs.len))
    if game.isReal(id) and game.isNational(id) == isNational and id notin result: result.add id

func listRounds(game: Game; competition: CompetitionId): seq[int] =
  ## Those that are still to come.
  let today = game.today.get
  result = @[]
  for number, round in game.competitions[competition].rounds:
    if round.leg != secondLeg and round.date.isSome and today < round.date.get and
        round.date.get.month != lastMonth: result.add number

proc draw(chance: var Random; game: Game; teams: Teams; number: int): Arrangement =
  ## Any two teams in any round. Every tenth match should be today, for which it is too late.
  let playable = toSeq(game.competitions.ids).filterIt(game.listRounds(it).len > 0)
  let id = chance.oneOf(playable)
  template competition: untyped = game.competitions[id]
  let round = chance.oneOf(game.listRounds(id))
  let some = teams[competition.kind == international]
  let home = chance.below(some.len)
  let away = (home + 1 + chance.below(some.len - 1)) mod some.len
  result = Arrangement(proposal: Proposal(competition: id, round: round,
                                          teams: [some[home], some[away]]),
                       start: competition.rounds[round].date.get, reason: chance.oneOf(reasons))
  if number mod 10 == 0: result.start = game.today.get
  elif competition.kind == league and chance.below(2) == 0:
    (result.direction, result.limit) = (backward, game.today)

proc arrange(memory: OriginalMemory; computer: Computer; wish: Arrangement) =
  ## Ask the original for the match.
  let (limit, proposal) = (wish.limit.get(Date()), wish.proposal)
  memory.writeBytes(reasonAt, wish.reason & "\0")
  discard computer.call(
    arrangeAt, {eax: wish.start.day, edx: wish.start.month, ebx: wish.start.year - firstYear,
                ecx: limit.day},
    [limit.month, int(proposal.competition), proposal.round, int(proposal.teams[homeSide]),
     int(proposal.teams[awaySide]), (if wish.direction == backward: -1 else: 1), int(reasonAt)])

proc arrangeMany(path: string) =
  let days = newWorldDays(path, hearNews)
  let doors = days.newPhotoDoors
  let organizer = days.world.newOrganizer(days.display, doors, pageBugs)
  doors.connectPrizes(organizer)
  var chance = Random(state: 2)
  let teams = [chance.pickTeams(days.world.game, false), chance.pickTeams(days.world.game, true)]
  var pagesRead = 0
  for number in 1 .. matches:
    let wish = chance.draw(days.world.game, teams, number)
    pagesRead += days.doStep("match " & $number & ", " & $wish,
      hosted = proc () = days.hosted.memory.arrange(days.hosted, wish),
      own = proc () = organizer.planner.arrange(wish))
  check pagesRead > 0
  days.compareWorlds("all matches")
  days.close

suite "arranging matches in a world":
  comparedTest "finds the same days and grounds from August on, and tells the same":
    arrangeMany(seasonFolder / "1997-08")
  comparedTest "finds them from February on":
    arrangeMany(seasonFolder / "1998-02")
