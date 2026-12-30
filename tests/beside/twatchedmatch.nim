## The course of matches in a world, and what somebody sees of one, against the original's.

import std/[hashes, options, os, sequtils, strutils, times]
import helpers/[differences, displays, known_runs, match_days, pairs, player, states, suites, walks,
                watched_days, world_days]
import host/[addresses, computer, devices, live_game, processor, slots]
import io/[comments_file, game_files]
import original_saves/[fixture_reader, original_memory]
import play/[doors, whole_game]
import sim/[bugs, lists, random]
import sim/competitions/rounds
import sim/matches/matches
import ui/[match_report, tactics]
import sim/clubs except Player
import play/days/football_year except Player
import sim/matches/contests except Player
import world/worlds except Player
from world/game_store import newGameStore

# --- Watched matches ---
# Whole matches that somebody watches in a world, against the original's: the same page all the
# time, and in the end the same game. Watching does not change how a match goes.

const
  speedStep = 5 ## when somebody presses the space bar, which lets the match go faster
  fastSteps = 10 ## for which it does so at least
  firstSubstitute = 13
  teamPages = 2
  otherCode = 0x10000'u32.listed .. 0x5422B'u32.listed
  beforeComment = 0x5DC6A'u32.listed

type
  Watched = tuple[month: string, day, match: int, rule: Option[AfterDraw]]
    ## One of the matches of a day, with another rule for a draw if there is one.
  Film = ref object
    ## Every page of a match, noted when its own code, not that of other pages, looks at the time.
    last: string
    pages: seq[Hash]

const watched: array[4, Watched] = [
  ("1997-08", 9, 4, none(AfterDraw)), ("1997-11", 4, 0, some(penaltyShootout)),
  ("1997-11", 4, 1, some(suddenDeath)), ("1998-05", 13, 0, none(AfterDraw))]

proc film(computer: Computer; match: int): Film =
  ## The original also looks at the time in the matches after this one.
  let film = Film()
  computer.onReaching(readTimeAt, proc (computer: Computer) =
    let caller = computer.memory.read(computer.processor[esp], Address)
    if caller in otherCode or caller == beforeComment: return
    let memory = computer.memory
    if memory.readFixtures(memory.readToday.get)[match].isPlayed: return
    if not equalMem(computer.memory.place(pagePixelsAt, sizeof(Picture)), film.last.cstring,
                    film.last.len) or film.last == "":
      film.last = computer.memory.readBytes(pagePixelsAt, sizeof(Picture))
      film.pages.add film.last.hash)
  film

proc goOn(pair: Pair; step: int): bool =
  ## Leave a page, or let the match go on. Returns whether it is over.
  if pair.original.has(doneControl): pair.press(doneControl, "page " & $step).isSome
  else:
    pair.act("step " & $step, proc (player: Player) =
      if step == speedStep: player.computer.input.pressKey(uint16(' '))
      player.wait).isSome

proc lookAround(pair: Pair) =
  ## Look at everything about the match so far, and at the tactics of the other team.
  for view in [homePlayersView, incidentsView, statisticsView, awayPlayersView]:
    pair.press(ord(view), $view)
  pair.press(tacticsTargets[awaySide], "their tactics")
  pair.press(doneControl, "back from their tactics")

proc replaceCaptain(pair: Pair; captain: int) =
  ## Bring on a substitute for the captain, so that somebody else has to become it.
  pair.press(tacticsTargets[homeSide], "our tactics")
  pair.act("the substitution", proc (player: Player) =
    player.drag(shirtTarget + captain - 1, shirtTarget + firstSubstitute - 1))
  for (control, where) in [(doneControl, "enough changed"), (yesControl, "yes, change him"),
                           (doneControl, "the new captain")]:
    pair.press(control, where)

proc timePlayed(player: Player): Duration = player.computer.clock.date - dateTime(1998, mJan, 1)

proc lendFromArsenal(memory: OriginalMemory) =
  ## Let somebody in the first of the other matches belong to a club that a person leads. Then it is
  ## of interest, and is not played while another one is watched.
  for fixture in memory.readFixtures(firstMatchDay):
    if arsenal in fixture.teams: continue
    let id = memory.readClub(fixture.teams[homeSide]).squad[0].get
    var player = memory.readPlayer(id)
    player.club = some(arsenal)
    memory.writePlayer(id, player)
    return

proc playInParts() =
  ## A match with a stop, a change of speed, an injury and all breaks.
  let days = newWatchedDays(mainMenu.makePath)
  let own = days.newMatchYear(differsWhenWatched = true)
  days.goTo(firstMatchDay)
  days.vary(proc (memory: OriginalMemory) =
    memory.healArsenal
    memory.lendFromArsenal)
  days.prepareNotes
  days.compareWalk("the matches", playMatchesAt, proc () = own.perform(matchesArePlayed),
                   proc (pages: Pair) =
    pages.act("the kick-off", proc (player: Player) = player.kickOff)
    pages.lookAround
    pages.replaceCaptain(days.world.game.clubs[arsenal].captain)
    var step = 1
    var fast = newSeq[Duration](pages.players.len)
    while not pages.goOn(step):
      for i, player in pages.players:
        if step == speedStep: fast[i] -= player.timePlayed
        elif step == speedStep + fastSteps: fast[i] += player.timePlayed
      inc step
    check abs((fast[^1] - fast[0]).inMilliseconds) < fast[0].inMilliseconds div 20
    note(int(fast[^1].inMilliseconds)))
  days.close

proc comparePages(watched: Watched) =
  ## Watch a match in both.
  let (month, day, match, rule) = watched
  let days = newWatchedDays(seasonFolder / month)
  let own = days.newMatchYear(differsWhenWatched = true)
  days.goTo(day)
  days.vary(proc (memory: OriginalMemory) =
    if rule.isSome: memory.setRule(day, match, rule.get)
    memory.setWatched(day, match))
  days.prepareNotes
  let where = month & ", match " & $match
  var films: seq[Film]
  for computer in (if isAlone(): @[days.screen] else: @[days.hosted, days.screen]):
    films.add computer.film(match)
  days.compareWalk(where, playMatchesAt, proc () = own.perform(matchesArePlayed),
                   proc (pages: Pair) = pages.watchToEnd(where))
  check films[^1].pages.len > 300
  check films[0].pages == films[^1].pages
  for page in films[^1].pages: note(page)
  days.close

proc playAlone(watched: Watched; isWatched: bool; kept: set[Bug] = {};
               drawsNumbers = false; key = none(char)): tuple[world: World, watcher: QuickWatcher] =
  ## Play a match as ChampyToo does, without the original. Returns how the world is afterwards, but
  ## not whether the match was watched. Something on the pages of the teams, which come first, can
  ## draw numbers, and a key can be pressed.
  let (month, day, match, rule) = watched
  let player = restoreFrom(seasonFolder / month)
  if rule.isSome: player.computer.memory.setRule(day, match, rule.get)
  player.computer.memory.write(todaysDayAt, uint8(day))
  result = (player.computer.readWorld, newQuickWatcher())
  player.close
  let world = result.world
  let watcher {.cursor.} = result.watcher
  watcher.key = key
  if drawsNumbers:
    watcher.atPage = proc () =
      if watcher.pages.len <= teamPages: discard world.random.below(2)
  let today = world.game.today.get
  template fixtures: untyped = world.calendar.days[today.month][today.day].fixtures
  fixtures = @[fixtures[match]] # as one that is watched would be played before the others
  template fixture: untyped = fixtures[0]
  (fixture.place, fixture.isToBeShown) = (0, isWatched)
  let lines = readFile(gameFolder / commentaryFile).readComments
  world.newGameParts(result.watcher, newDoors(), newGameStore(newFolder()), lines, kept).perform(
    matchesArePlayed)
  check fixture.isPlayed
  fixture.isToBeShown = false
  world.changeReports(proc (number: int; report: var MatchReport) =
    if fixture.report == some(number): report.match.showing = notShown)

suite "a match that somebody watches":
  comparedTest "goes as in the original, with a stop, a change of speed, an injury and all breaks":
    playInParts()

  comparedTest "is said and shown the same all the time, in league and cup":
    for match in watched: match.comparePages

  test "goes the same way when nobody watches, unless that is to stay as it was":
    for match in watched[0 .. 1]:
      let unseen = match.playAlone(isWatched = false).world
      check findDifference(unseen[], match.playAlone(isWatched = true).world[]) == ""
      check findDifference(unseen[], match.playAlone(isWatched = true,
                                                     drawsNumbers = true).world[]) == ""
      let before = match.playAlone(isWatched = true, kept = {watchedMatchesDiffer}).world
      check findDifference(unseen[], before[]) != ""

  test "stops once when somebody presses a key":
    func countStops(watcher: QuickWatcher): int = watcher.pages.countIt(" min" in it)
    check watched[0].playAlone(isWatched = true).watcher.countStops == 0
    check watched[0].playAlone(isWatched = true, key = some('x')).watcher.countStops == 1

  test "leaves no traces of its comments, unless they are to stay":
    let usual = watched[0].playAlone(isWatched = true)
    let before = watched[0].playAlone(isWatched = true, kept = {commentTraces})
    check usual.watcher.pages.len == before.watcher.pages.len
    check usual.watcher.pages != before.watcher.pages
    check findDifference(usual.world[], before.world[]) == ""

# --- The course of a match ---
# The course of matches in a world, against the original's: results, reports, tables, money, and
# the luck that is left.

const
  withShootout = [penaltyShootout, extraTimeAndPenalties, awayGoalsAndPenalties,
                  awayGoalsAndExtraTime, suddenDeath, extraTimeAndAwayGoals]
  shootoutLuck = 4'u32 ## with which there is one with each of them

proc compareDays(month: string; daysOfMonth: Slice[int]; rule = none(AfterDraw)): int {.
    discardable.} =
  ## Play all matches of some days of a recorded month, each with this rule for draws if there is
  ## one. Returns how many had a shootout.
  let days = newWorldDays(seasonFolder / month)
  let own = days.newMatchYear
  let before = days.world.reports.len
  for day in daysOfMonth:
    days.goTo(day)
    if rule.isSome:
      days.vary(proc (memory: OriginalMemory) =
        memory.writeRandom(Random(state: shootoutLuck))
        for match in memory.matchesOf(day): memory.setRule(day, match, rule.get))
    days.prepareNotes
    days.compareStep("the matches of $1-$2".format(month, day), playMatchesAt,
                     proc () = own.perform(matchesArePlayed))
  result = countIt(before ..< days.world.reports.len,
                   days.world.reports[it].match.teams[homeSide].score.shootout >= 0)
  days.close

proc playFinal(kept: set[Bug]): World =
  ## Play a final in a ground too small for its fans.
  let player = restoreFrom(seasonFolder / "1998-05")
  player.computer.memory.write(todaysDayAt, 13'u8)
  result = player.computer.readWorld
  player.close
  result.newMatchYear(newQuickWatcher(), newDoors(), kept).perform(matchesArePlayed)

suite "the course of a match":
  comparedTest "is the original's":
    compareDays("1997-08", 1 .. 9)
    compareDays("1997-11", 19 .. 19) # with a derby
    compareDays("1997-11", 14 .. 14) # of national teams
    compareDays("1998-05", 13 .. 13)

  comparedTest "is the original's whatever has to happen after a draw":
    for rule in withShootout: check compareDays("1997-11", 4 .. 4, some(rule)) > 0

  test "changes with each mistake that is left out":
    let asBefore = playFinal(allBugs)
    for bug in [wrongFouler, Bug.hushedCrowd]:
      check findDifference(playFinal(allBugs - {bug})[], asBefore[]) != ""
