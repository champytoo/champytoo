## The matches of a day in a world, and the page about each, against those of the original.

import std/[options, os, sequtils]
import helpers/[displays, known_runs, led_years, match_days, new_worlds, pairs, person_walks,
                player, states, suites, visits, walks, world_days]
import host/[addresses, computer, devices, live_game, processor, slots]
import original_saves/[fixture_reader, game_reader, original_memory]
import play/doors
import play/matches/[match_host, match_report, match_show]
import play/teams/team_pages
import sim/[clubs, lists]
import sim/competitions/rounds
import sim/matches/[course, matches]
import sim/teams/[availability, squads, team_sheets]
import ui/[match_report, tactics]
import world/[guests, match_traces, soundness]
import play/days/football_year except Player
import sim/matches/contests except Player
import world/worlds except Player
from ui/page_parts import doneTarget
from io/comments_file import readComments
from io/game_files import commentaryFile

# --- Matches ---
# The matches of a day in a world, against those of the original: the same results, reports,
# tables, news and luck.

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
  let own = days.newMatchYear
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
  let own = days.newMatchYear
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
  let own = days.newMatchYear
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
        for side, team in world.readReport(fixture.report.get).match.teams:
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

# --- Reports ---
# The page about a match of a world, during it and later, against the original's.

const
  showReportAt = 0x20868'u32
  rateMatchAt = 0x1E6B0'u32
  loadReportAt = 0x3BDF4'u32
  hintedCounts = [passesMade, tacklesAgainstChance, overallRating]
  emptyPlace = (x: 320, y: 70)
  views = [awayPlayersView, homePlayersView, incidentsView, statisticsView, ratingsView]
  mostReports = 12

proc pointAt(pages: Pair; count: Count; where: string) =
  ## Move the pointer to a heading of the numbers of the players.
  pages.act(where, proc (player: Player) =
    let place = player.computer.memory.readControl(countTargets.a + ord(count)).middle
    player.moveMouse(MouseState(x: place.x, y: place.y))
    player.wait)

proc pointNowhere(pages: Pair; where: string) =
  pages.act(where, proc (player: Player) =
    player.moveMouse(MouseState(x: emptyPlace.x, y: emptyPlace.y))
    player.wait)

proc lookThrough(pages: Pair; where: string) =
  ## Look at all that is said about a match.
  for view in views:
    let place = where & ", " & $view
    pages.press(ord(view), place)
    if view != awayPlayersView: continue
    for count in hintedCounts: pages.pointAt(count, place & ", " & $count)
    pages.pointNowhere(place & ", no hint")

proc openReport(visit: TeamVisit; number: int) =
  ## The original reads a report into the place of the current match.
  let (days, doors, where) = (visit.days, visit.parts.doors, "report " & $number)
  let report = visit.world.readReport(number)
  days.walkStep(where,
    proc () =
      let (computer, memory) = (days.hosted, days.hosted.memory)
      computer.call(loadReportAt, {eax: memory.readSlot, edx: number - 1})
      memory.writeBytes(textPlace, "\0")
      computer.call(showReportAt, {eax: int(textPlace)}),
    proc () = doors.openReport(report),
    proc (pages: Pair) =
      pages.lookThrough(where)
      pages.press(doneControl, where & ", done"))

func pickReports(world: World): seq[int] =
  ## Some of all, so that everything that can happen is in one of them, and some with penalties.
  result = @[]
  var (kinds, shootouts) = (default(set[IncidentKind]), 0)
  for i in 0 ..< world.reports.len:
    let report = world.reports[i]
    var isNew = false
    for incident in report.match.incidents:
      if incident.kind notin kinds: isNew = true
      kinds.incl incident.kind
    if report.match.period == shootout and shootouts < 2:
      isNew = true
      inc shootouts
    if (isNew or i mod 97 == 0) and result.len < mostReports: result.add i + 1

proc stopMatch(visit: TeamVisit; title: string; walk: proc (pages: Pair)) =
  ## Look at the match that is played now.
  let (days, teamPages) = (visit.days, visit.parts.teamPages)
  days.walkStep(title, proc () =
    discard days.hosted.call(rateMatchAt, {eax: ord(false)})
    days.hosted.memory.writeBytes(textPlace, title & "\0")
    discard days.hosted.call(showReportAt, {eax: int(textPlace)}),
    proc () =
      teamPages.ratePlayers
      teamPages.showMatch(title), walk)

suite "the page about a match in a world":
  for month in ["1998-03", "1998-06"]:
    comparedTest "is the original's, " & month:
      let path = seasonFolder / month
      if not fileExists(path): skip()
      else:
        let visit = newTeamVisit(path)
        let picked = visit.world.pickReports
        check picked.len > 3
        for number in picked: visit.openReport(number)
        visit.close

  comparedTest "is the original's during a match, and leads to both teams":
    let visit = newTeamVisit(inMatch)
    const (captain, substitute) = (10, 12)
    visit.change(arsenal, proc (club: var Club) = club.captain = captain)
    let ours = visit.world.current.match.findSide(arsenal).get
    visit.stopMatch("Half Time", proc (pages: Pair) =
      pages.lookThrough("at half time")
      pages.press(tacticsTargets[ours.other], "the other team")
      pages.press(doneControl, "the other team, done")
      pages.press(tacticsTargets[ours], "our team")
      pages.act("the captain goes off", proc (player: Player) =
        player.drag(shirtTarget + substitute - 1, shirtTarget + captain - 1))
      pages.press(doneControl, "our team, done")
      pages.press(yesControl, "our team, sure")
      pages.press(doneControl, "the new captain")
      pages.press(doneTarget, "at half time, done"))
    visit.compareGames("the change of a team")
    visit.close

# --- Two persons in a match ---
# Matches of two persons in a world, also with each other and what can come after a draw, against
# those of the original.

const (chelsea, everton) = (ClubId(620), ClubId(640))

proc letDecide(day: int; rule: AfterDraw): proc (memory: OriginalMemory) =
  ## What happens after a draw of the persons' teams on this day.
  return proc (memory: OriginalMemory) =
    for place, fixture in memory.readFixtures(memory.readToday.get):
      if chelsea in fixture.teams: memory.setRule(day, place, rule)

suite "a world's matches of two persons":
  comparedTest "are those of the original up to the penalties":
    let led = playLed("1998-03", 28, @[arsenal, chelsea], luck = 9,
                      letDecide(day = 28, penaltyShootout))
    check led.matches.len == 1
    check led.matches.anyIt(it.isMatchOf(arsenal, chelsea) and it.decision == awayByPenalties)

  comparedTest "are the same with extra time, for ten men":
    let led = playLed("1998-01", 18, @[chelsea, everton], luck = 12,
                      letDecide(day = 18, extraTimeAndPenalties))
    check led.matches.anyIt(it.isMatchOf(chelsea, everton) and
                            it.teams[homeSide].score.extraTime > 0)
    check led.has(dismissal)

  comparedTest "are those of the original one after the other, each at the usual speed at first":
    let led = playLed("1997-08", 30, @[arsenal, chelsea])
    check led.matches.len == 2

# --- What a match asks for ---
# What a match asks of its world, and what else it changes there: who is away with his country, who
# may not play in a cup, and what an injury does.

type Known = object
  ## What is known of players.
  away: seq[PlayerId]
  bars: seq[Option[Notice]]

const
  march = seasonFolder / "1998-03"
  dayAway = 23 ## of that month, when many countries play soon
  blows = 6000
  playerStep = 7 ## who is asked about

proc playWithoutTakers(contest: var Contest) {.gcsafe.} =
  ## Nobody is chosen for corners and free kicks. The original then takes the wearer of a shirt 0,
  ## whom there is not, and can crash when it tells of him.
  contest.random = Random(state: 1)
  contest.match.showing = wholeMatch
  for side in MatchSide:
    contest.prepare(side)
    template club: untyped = contest.clubOf(side)
    (club.corners, club.freeKicks) = (0, 0)
  contest.playMatch

proc watchWithoutTakers(): QuickWatcher =
  let player = restore(inMatch)
  let world = player.computer.readWorld
  world.current = player.computer.readCurrentMatch
  player.close
  result = newQuickWatcher()
  let show = MatchShow(display: result, pages: world.newTeamPages(result, newDoors()),
                       lines: readFile(gameFolder / commentaryFile).readComments)
  world.withContest(world.newWorldStage(show), {}, contest): contest.playWithoutTakers

func hitInTurn(match: Match; blow: int): tuple[player: PlayerId; isHead: bool] =
  ## Who is hurt next.
  let team = match.teams[homeSide.after(blow mod 2)]
  (team.appearances[blow mod lineupSize + 1].wearer.get, blow mod 3 == 0)

proc addGuests(visit: TeamVisit) =
  ## Let another team have players who are made up for it. They are in no exchange. The original
  ## lists such teams by their numbers, so it is one behind the others.
  let last = visit.world.filledTeams.mapIt(int(it)).foldl(max(a, b), 0)
  for team in visit.game.clubs.ids:
    let size = visit.game.clubs[team].squadSize
    if int(team) > last and size in 1 .. lineupSize: visit.fillUp(team)
    if visit.world.guests.len > 0: return

proc hurtMany(): int =
  ## Hurt somebody again and again: so often that some never recover, and others take their places.
  ## Returns how many of those there are.
  let visit = newTeamVisit(inMatch)
  visit.addGuests
  check visit.world.guests.len > 0
  let (days, world, match) = (visit.days, visit.world, visit.world.current.match)
  let before = world.game.players
  days.doStep("many injuries", proc () =
    for blow in 1 .. blows:
      let (player, isHead) = match.hitInTurn(blow)
      days.hosted.call(injureAt, {eax: int(player), edx: ord(isHead), ebx: -1, ecx: ord(true)}),
    proc () =
      world.withContest(world.newWorldStage(MatchShow()), {}, contest):
        for blow in 1 .. blows:
          let (player, isHead) = match.hitInTurn(blow)
          contest.stage.injure(contest, player, isHead))
  visit.compareGames("many injuries")
  result = 0
  for id, player in world.game.players:
    if player.ability != before[id].ability: inc result
  visit.close

proc askAboutAll(world: World; members: seq[PlayerId]; cups: seq[CompetitionId]): Known =
  ## What the stage knows of these, as if each played for his club in every cup.
  var known = Known()
  world.withContest(world.newWorldStage(MatchShow()), {}, contest):
    for player in members:
      if contest.stage.isWithCountry(contest, player): known.away.add player
      contest.team(homeSide).club = contest.game.players[player].club
      for cup in cups:
        contest.match.competition = some(cup)
        known.bars.add contest.stage.findCupBar(contest, homeSide, player)
  known

proc askAboutAll(computer: Computer; clubs: seq[ClubId]; members: seq[PlayerId];
                 cups: seq[CompetitionId]): Known =
  ## The same in the original.
  const bars = [none(Notice), some(cupTied), some(justMoved)]
  result = Known()
  for place, player in members:
    if (computer.call(isAwayAt, {eax: int(player)}) and 0xFF) != 0: result.away.add player
    for cup in cups:
      result.bars.add bars[computer.call(findCupBarAt, {
        eax: int(player), edx: int(clubs[place]), ebx: int(cup)}) and 0xFF]

proc compareKnowledge() =
  let days = newWorldDays(march)
  days.goTo(dayAway)
  let world = days.world
  let members = world.game.players.ids.toSeq.filterIt(
    world.game.players[it].club.isSome and int(it) mod playerStep == 0)
  let clubs = members.mapIt(world.game.players[it].club.get)
  let cups = world.game.competitions.ids.toSeq.filterIt(
    world.game.competitions[it].kind in {european, domesticCup})
  let (hosted, own) = (new Known, new Known)
  days.doStep("what is known", proc () = hosted[] = days.hosted.askAboutAll(clubs, members, cups),
              proc () = own[] = world.askAboutAll(members, cups))
  if not isAlone():
    check hosted[].away == own[].away
    check hosted[].bars == own[].bars
  note($own[].away & $own[].bars)
  check own[].away.len > 150
  check own[].bars.count(some(cupTied)) > 15
  days.close

suite "a match in its world":
  test "tells who takes corners when nobody was chosen for them":
    let watcher = watchWithoutTakers()
    check watcher.hasRead("takes the corner kick") or watcher.hasRead("Corner to be taken by")

  comparedTest "hurts players for as long, and lets others take the places of who never recovers":
    check hurtMany() > 3

  comparedTest "knows who is with his country, and who is cup-tied or came too late":
    if fileExists(march): compareKnowledge() else: skip()

# --- Matches of a person ---
# Matches in a world that somebody leads a team in, against those of the original.

const (england, denmark) = (ClubId(755), ClubId(754))

suite "a world's matches with people":
  test "are those of the original for a club":
    let led = playLed("1998-02", 7, @[arsenal])
    check led.seen == {low(Sight) .. high(Sight)} # also a team that cannot play, and new players

  test "are the same for a national team, and when somebody watches others":
    const (day, watched) = (6, 3)
    let led = playLed("1998-06", day, @[england], luck = 11,
                      proc (memory: OriginalMemory) = memory.setWatched(day, watched))
    check led.matches.len == 2
    check led.matches.anyIt(it.isMatchOf(england, denmark))
    check led.seen >= {teamNamed, questionAsked, playerReplaced, reportSeen}
