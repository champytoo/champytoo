## The first days of a game that a world has created itself. Nothing was played yet, so much is
## empty that is not so in a snapshot.

import std/[deques, options, os, sequtils]
import helpers/[displays, folders, invented_worlds, own_games, suites]
import play/[doors, everybody]
import play/competitions/organizer
import play/days/[football_year, season_end]
import play/managers/job_days
import sim/teams
import sim/managers/manager_years
import sim/random
import ui/[controls, display, lettering, menus, messages, page_parts]
import world/[jobs, soundness]

const
  days = 20
  endsOfLeagues = {belgiansFinish, dutchFinish, spaniardsFinish}
  leaguesOfGames = [{england}, {scotland, germany, france}, {italy, spain, netherlands},
                    {belgium, portugal}]

func findTeam(game: Game): ClubId =
  ## The last club of the first league. The first ones may play for a cup within these days, and
  ## nobody names a team for that.
  let division = game.leagues[game.listPlayed[0]].divisions[0]
  game.clubs.ids.toSeq.filterIt(game.clubs[it].division == some(division))[^1]

proc begin(leagues: set[Country]; display: Display = nil): People =
  ## A new game in which a person leads a team of the first league.
  let world = newInventedWorld(leagues)
  result = newPeople(world, if display != nil: display
                            else: newQuietDisplay(readGameFonts().measure, isRead = true))
  let news = News()
  let team = world.game.findTeam
  world.join(team, world.game.newManager(team, "Ada", "Lovelace"), news)
  news.show(result.display)

proc beginYears(people: People): WorldYear =
  ## The money from competitions belongs to their matches, which are not played yet.
  people.newWorldYear(newDoors(refuse = proc (what: string) = discard))

proc perform(year: WorldYear; people: People; step: DayStep) =
  ## Do a step, and see whether the world still hangs together. Nobody is there for menus and saves.
  try: year.perform(step)
  except UnfinishedStep: return
  let fault = people.world.findFault
  doAssert fault == "", "after " & $step & " on " & $people.world.game.today.get & fault

proc playDays(leagues: set[Country]) =
  ## Play the first days, in the usual order.
  let people = begin(leagues)
  let year = people.beginYears
  year.goOnAfterStart(isSavedGame = false)
  var played = 0
  doAssert people.world.game.hasLeader
  while played < days:
    let step = year.nextStep.get
    year.perform(people, step)
    if step == talksGoOn: inc played # the last one that every day has
    year.goOn(step)

proc countDays(key = none(char)): int =
  ## How many days go by from one main menu to the next, when the player presses a key after the
  ## first one?
  let watcher = newQuickWatcher()
  let people = begin({england}, watcher)
  let year = people.beginYears
  year.goOnAfterStart(isSavedGame = false)
  var left = none(Date)
  result = 0
  while result == 0:
    let step = year.nextStep.get
    let today = people.world.game.today.get
    if step == menuOpens:
      if left.isSome: result = left.get.daysUntil(today)
      left = some(today)
      people.world.game.lastTurn = left
      watcher.key = key
    year.perform(people, step)
    year.goOn(step)

proc clickThroughDays(button: MouseButton; escapesAfter = 0): int =
  ## How many days go by in the window from one main menu to the next, when the player goes on with
  ## this button, and presses Escape after so many days if that is not 0?
  var days = 0
  proc prepare(clicker: Clicker; world: World) =
    var left = none(Date)
    (clicker.numbers, clicker.words) = (newGameClicks.toDeque, newGameNames.toDeque)
    clicker.decide = proc (clicker: Clicker) =
      if not clicker.isAtMenu:
        clicker.click(if clicker.has(doneTarget): doneTarget else: noTarget)
      elif left.isNone:
        left = world.game.today
        clicker.click(ord(goOnItem), button)
      else:
        days = left.get.daysUntil(world.game.today.get)
        clicker.leave
    var hasEscaped = escapesAfter == 0
    clicker.atGlance = proc (clicker: Clicker) =
      if not hasEscaped and left.isSome and
          left.get.daysUntil(world.game.today.get) == escapesAfter:
        hasEscaped = true
        clicker.enter("\e")
  let folder = newFolder()
  discard folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                          gameFolder = inventedFolder)
  days

proc playEverything(leagues: set[Country]) =
  ## Do every step on the first day, also those of other days. Only the end of a league needs its
  ## whole table.
  let people = begin(leagues)
  let year = people.beginYears
  for step in DayStep:
    if step notin endsOfLeagues: year.perform(people, step)

proc comeAndGo(people: People; count: int) =
  ## So many people lead the same team after each other, and stop playing.
  let (world, news) = (people.world, News())
  let team = world.game.findTeam
  for number in 1 .. count:
    let before = world.game.clubs[team].manager.get
    world.join(team, world.game.newManager(team, "Charles", "Babbage"), news)
    world.retire(before)
    let fault = world.findFault
    doAssert fault == "", "after " & $number & fault

func findRival(game: Game): ManagerId =
  ## A manager whose club has another one: the database has two.
  for id, manager in game.managers:
    if manager.club.isSome and game.clubs[manager.club.get].manager != some(id): return id
  raise newException(KeyError, "every manager has a club of his own")

func findOtherThan(game: Game; club: ClubId): ManagerId =
  ## The manager of another club.
  for id, manager in game.managers:
    if manager.club.isSome and manager.club != some(club) and
        game.clubs[manager.club.get].manager == some(id): return id
  raise newException(KeyError, "no other club has a manager")

proc letRivalRetire(kept: set[Bug]; isVacant: bool): tuple[isGone, isInCharge: bool] =
  ## Nobody else retires at the end of this season. Is he gone then, and is the one who has the job
  ## still there?
  let world = begin({england}).world
  template game: untyped = world.game
  let rival = game.findRival
  let club = game.managers[rival].club.get
  if isVacant: world.dismiss(club)
  let before = game.clubs[club].manager
  for id, manager in game.managers.items.mpairs:
    manager.yearsInGame = if ManagerId(id) == rival: 99 else: 0
  game.seasonsBegun = 2
  let display = newQuietDisplay(readGameFonts().measure, isRead = true)
  newPeople(world, display, kept).endSeason
  (game.managers[rival].club != some(club), game.clubs[club].manager == before)

proc hireRival(kept: set[Bug]; isVacant = false): tuple[isHired, isInCharge: bool] =
  ## The one of two managers who does not have the job gets one at another club, or if `isVacant` at
  ## his own one, which has nobody any more. Does he have it, and does the other one keep his?
  let world = begin({england}).world
  template game: untyped = world.game
  let rival = game.findRival
  let club = game.managers[rival].club.get
  let other = game.clubs[club].manager
  let team = if isVacant: club else: game.managers[game.findOtherThan(club)].club.get
  world.dismiss(team)
  let display = newQuietDisplay(readGameFonts().measure, isRead = true)
  newPeople(world, display, kept).appoint(team, rival)
  (game.clubs[team].manager == some(rival), game.clubs[club].manager == other)

suite "a game that a world has created":
  for leagues in leaguesOfGames:
    test "goes through its first days with " & $leagues: playDays(leagues)
  test "can do every step on its first day":
    for leagues in leaguesOfGames: playEverything(leagues)
  test "stops at the main menu when the player presses a key for that":
    let days = countDays()
    check days > 1
    for key in ['m', 'M', backCharacter]: check countDays(some(key)) == 1
    check countDays(some('x')) == days
    check clickThroughDays(leftButton) > 4
    check clickThroughDays(leftButton, escapesAfter = 4) == 4
  test "goes on day by day when the player clicks Done with the right button":
    check clickThroughDays(rightButton) == 1
  test "has clubs with two managers, of whom one can retire without the other":
    check letRivalRetire({}, isVacant = false) == (true, true)
    check letRivalRetire({}, isVacant = true) == (true, true)
    check letRivalRetire({mistakenRetirement}, isVacant = false) == (true, false)
    check letRivalRetire({mistakenRetirement}, isVacant = true) == (true, true)
  test "lets one of two managers go to another club without the other":
    check hireRival({}) == (true, true)
    check hireRival({mistakenRetirement}) == (true, false)
    check hireRival({}, isVacant = true) == (true, false)
  test "keeps the winners of all years":
    const count = 40
    let people = begin({england})
    let organizer = newOrganizer(people.world, people.display, newDoors())
    let cup = people.world.game.famous[faCup]
    let before = people.world.campaigns[cup].finals
    for number in 1 .. count:
      organizer.keepHistory(cup, ClubId(number), ClubId(0), hasFinal = true, isShared = false)
    let finals = people.world.campaigns[cup].finals
    check finals.len == before.len + count
    check finals[0].winner == some(ClubId(count))
    check finals[^1] == before[^1]
  test "has room for all who come and go over the years":
    const count = 40
    let people = begin({england})
    let before = people.world.game.managers.len
    people.comeAndGo(count)
    check people.world.game.managers.len == before + count
    check people.world.game.humans.len == 1
    let organizer = people.beginYears
    organizer.goOnAfterStart(isSavedGame = false)
    while people.world.game.daysPlayed < days:
      let step = organizer.nextStep.get
      organizer.perform(people, step)
      organizer.goOn(step)
