## Playing ChampyToo alone in ways that nobody planned, and once more from the same world.

import std/[algorithm, deques, options, os, random, sequtils, strutils, times]
import differences, own_games, suites
import app/[controller, exchange, player_input]
import play/menus/game_shelf
import sim/[calendar, football_year, teams]
import ui/[controls, menus, messages, page_parts, squad]
from folders import gameFolder, newFolder
from world/game_store import readSavedGame, toFile

# --- Directions ---
# Whether somebody with a controller finds their way on a page: each direction has to lead there,
# and everything has to be found.

const ways = [(leftCommand, "left"), (rightCommand, "right"), (upCommand, "up"),
              (downCommand, "down")]

proc press(page: ShownPage; start: Control; command: Command): Control =
  ## Where a direction leads to from something on the page.
  var (controller, screen) = (Controller(), Screen(page: page))
  (screen.mouse.x, screen.mouse.y) = start.middle
  for event in controller.press(screen, command): screen.mouse = event.mouse
  controller.findSelected(screen).get

func isStraight(start, goal: Control; command: Command): bool =
  ## Is the goal more to the side of this direction than to any other? One in the same row or column
  ## can also be the other end of that, and the next column of a list can be shorter than this one.
  let (across, down) = (goal.middle.x - start.middle.x, goal.middle.y - start.middle.y)
  let isInRow = abs(down) * 2 < max(start.height, goal.height)
  let isInColumn = start.x == goal.x
  let isNextColumn = abs(start.width - goal.width) <= 1 and abs(start.height - goal.height) <= 1
  case command
  of leftCommand: isInRow or isNextColumn and across < 0 or -across >= abs(down)
  of rightCommand: isInRow or isNextColumn and across > 0 or across >= abs(down)
  of upCommand: isInColumn or down < 0
  else: isInColumn or down > 0

func goesAround(controls: seq[Control]; start, goal: Control; command: Command): bool =
  ## Does it lead from the last row of the screen to the first, or the other way? A column of a list
  ## can end before the others do, and what is in those is not on the way.
  let controls = controls.filterIt(it == goal or not (it.isEntry and it.x != start.x))
  case command
  of upCommand: controls.allIt(it.y + it.height > start.y and it.y < goal.y + goal.height)
  of downCommand: controls.allIt(it.y < start.y + start.height and it.y + it.height > goal.y)
  else: false

func describe(control: Control): string =
  "$# ($#, $#, $# x $#)" % [$control.number, $control.x, $control.y, $control.width,
                            $control.height]

proc findLost*(page: ShownPage): seq[string] =
  ## Which directions lead elsewhere, and what cannot be reached from the first thing on the page.
  result = @[]
  if page.controls.len == 0: return
  var reached = @[page.controls[0]]
  var place = 0
  while place < reached.len:
    let start = reached[place]
    for (command, name) in ways:
      let goal = page.press(start, command)
      if goal != start and not isStraight(start, goal, command) and
          not page.controls.goesAround(start, goal, command):
        result.add name & " from " & start.describe & " leads to " & goal.describe
      if goal notin reached: reached.add goal
    inc place
  for control in page.controls:
    if control notin reached: result.add "nothing leads to " & control.describe

# --- Repeated matches ---
# Playing matches of ChampyToo alone, and once more from the same world: they have to go the same
# way again, whatever the program has done before.

const
  slot* = 1 ## where the game is kept
  restoring* = [startTargets[restoreItem], slot]

type IsDone* = proc (world: World): bool {.nimcall, gcsafe.} ## so that it can remember nothing

func isInteresting(world: World; fixture: Fixture): bool =
  fixture.place == 0 or fixture.teams.anyIt(world.game.isNational(it))

proc askToSee(world: World) =
  ## Let the player want to see some of the next matches.
  for days in 0 .. 7:
    for fixture in world.calendar.fixturesOn(world.game.today.get.daysLater(days)):
      if world.isInteresting(fixture) and not fixture.isPlayed:
        var shown = fixture
        shown.isToBeShown = true
        world.calendar.change(shown)

proc playFirst*(folder: string; words: openArray[string]; clicks: openArray[int]; before: World;
                isDone: IsDone; isWatching = false; gameFolder = gameFolder): Played =
  ## Play until this is so. `before` becomes the world as it was in the main menu before that.
  var last = World()
  folder.playLeading(words, clicks, proc (clicker: Clicker; world: World): bool =
    if not clicker.isAtMenu: return false
    if isWatching: world.askToSee
    result = world.isDone
    if result: before[] = last[]
    else: last[] = world[],
    gameFolder = gameFolder)

proc playAgain*(world: World; isDone: IsDone; isWatching = false;
                gameFolder = gameFolder): Played =
  ## Load this world in a program that has just begun, and play what is left.
  let folder = newFolder()
  folder.putGame(world, slot, gameFolder)
  folder.playLeading([], restoring,
    proc (clicker: Clicker; world: World): bool =
      if clicker.isAtMenu and isWatching: world.askToSee
      clicker.isAtMenu and world.isDone,
    gameFolder = gameFolder)

proc compare*(first, again: Played; before: World) =
  ## Everything has to be the same in both but for the date of the last save.
  check first.wasClosed and again.wasClosed
  check first.world.reports.len > before.reports.len
  first.world.lastSave = again.world.lastSave
  check findDifference(first.world[], again.world[]) == ""

# --- Roaming ---
# Somebody who plays ChampyToo alone, clicks anything, and closes the window and opens it again.
#
# All of it follows from one number, so that whatever goes wrong can be done again.

from sim/random as luck import nil

type
  Roamer* = ref object
    seed: int
    chance: Rand
    folder: string ## for the saves
    gameFolder: string
    clicks: int ## still to come, and then only those that lead back to the main menu
    sinceMenu: int ## clicks since the main menu was open, or since a match has gone on
    missing: seq[int] ## shirts that need another wearer before the next match
    watched: int ## how often since then somebody has only looked at a match
    needsClub: bool ## Nobody plays, so somebody has to choose a club to get back there.
    untilClosed: int ## clicks before the window is closed
    trail: seq[string] ## what was done
    page: seq[string] ## the last one that said anything
    walked: int ## the number of the page on which the directions were checked last
    kept: World ## what the next start has to go on with, if that begins in the main menu
    world*: World ## as it is now

const
  mostVisited = 15 ## clicks on one way through the pages, before it leads back
  mostBack = 400 ## clicks that the way back can take: there can be much news
  mostTeams = 7 ## of those on the page to choose from; behind them there may be countries
  mostPersons = 2
  mostWatchedAtOnce = 30 ## looks at a match on average, before a click stops it
  mostWatched = 30_000 ## times that somebody looks at matches on one way, about 2000 for each
  mostPlayed = 60 ## clicks until the window is closed
  mostBegun = 10 ## the same for a new game, whose first day has much to do
  shownTrail = 60
  teamSize = 16
  someWords = ["", "7", "Ada", "9999999", "ar"]
  menuItems = toSeq(ord(low(MainItem)) .. ord(high(MainItem)))

func numbers(controls: seq[Control]): seq[int] = controls.mapIt(it.number).sorted

func hasShirts(controls: seq[Control]): bool =
  ## Is it the page of a team that a person leads? Another page has the first number too.
  allIt([shirtTarget, shirtTarget + teamSize - 1], it in controls.numbers)

func isMainMenu(controls: seq[Control]): bool = controls.numbers == menuItems

func isFirstMenu(controls: seq[Control]): bool =
  ## Is there nothing else but its items and the button to quit? A team has their numbers too.
  startTargets.allIt(it in controls.numbers) and controls.len == startTargets.len + 1

proc compare(kept, found: World) =
  let difference = findDifference(kept[], found[])
  doAssert difference == "", "the autosave has another world: " & difference

proc checkAutosave(roamer: Roamer; autosave: Autosave) =
  ## The file has to have the world of the last quiet moment.
  if autosave.world.isNone: return
  roamer.kept = World()
  let step = autosave.restore(roamer.kept, newGameStore(roamer.folder))
  readSavedGame(autosave.world.get.toFile.join).compare(roamer.kept)
  if step != menuOpens: roamer.kept = nil # the day goes on before anybody can look

proc checkStart(roamer: Roamer) =
  ## The game has to go on with that world. Only the four weeks until the player is asked about
  ## saving begin anew.
  if roamer.kept == nil: return
  roamer.kept.lastSave = roamer.world.lastSave
  roamer.kept.compare(roamer.world)
  roamer.kept = nil

proc choose(roamer: Roamer; controls: seq[Control]): int =
  ## What to click next. After many clicks mostly what leads back to the main menu.
  let isInMenu = controls.isMainMenu
  if isInMenu: (roamer.sinceMenu, roamer.watched, roamer.needsClub) = (0, 0, false)
  inc roamer.sinceMenu
  let canLeave = doneTarget in controls.numbers
  doAssert roamer.sinceMenu < mostBack, "there is no way back to the main menu"
  if isInMenu and roamer.chance.rand(2) == 0: return ord(goOnItem)
  let isLate = roamer.sinceMenu > mostVisited or roamer.clicks <= 0
  let isGoingBack = isLate and not roamer.needsClub and roamer.chance.rand(9) > 0
  if canLeave and (isGoingBack or roamer.chance.rand(3) == 0): return doneTarget
  roamer.chance.sample(controls).number

proc noteMissing(roamer: Roamer; page: seq[string]) =
  ## Remember what a page finds wrong with the team for a match, such as "You have selected him at
  ## No. 5." or that there are too few in the squad. That there is no captain is no matter.
  if "selected" notin page: return
  let place = page.find("No.")
  if place >= 0: roamer.missing = @[page[place + 2].strip(chars = {'.'}).parseInt]
  elif "squad" in page: roamer.missing = toSeq(1 .. teamSize)

proc nameTeam(roamer: Roamer; clicker: Clicker; controls: seq[int]) =
  ## Drag the shirts that need a wearer onto players, whoever they are.
  var rows = controls.filterIt(it < nameTarget)
  roamer.chance.shuffle(rows)
  for i, shirt in roamer.missing:
    if i < rows.len: clicker.drag(shirtTarget + shirt - 1, rows[i])
  roamer.trail.add "names " & $roamer.missing
  roamer.missing = @[]

proc checkDirections(roamer: Roamer; page: ShownPage) =
  ## Somebody with a controller has to find their way on each page too.
  if page.number == roamer.walked: return
  roamer.walked = page.number
  let lost = page.findLost
  doAssert lost.len == 0, "with a controller, " & lost.join("; ")

proc act(roamer: Roamer; clicker: Clicker; world: World) =
  ## Look at the page, and do something.
  let (page, isTyping) = (clicker.texts[^1], clicker.exchange.readTyping.isTyping)
  let controls = clicker.exchange.readControls
  roamer.checkDirections(clicker.exchange.readPage)
  if page.len > 0: roamer.page = page # not every click changes something
  if controls.isFirstMenu: # The game is over, and its world with it.
    roamer.trail.add "quits"
    clicker.click(doneTarget)
    return
  roamer.checkStart
  if "No Participants" in page: roamer.needsClub = true
  roamer.noteMissing(page)
  if roamer.untilClosed == 0 or roamer.clicks <= 0 and controls.isMainMenu:
    roamer.trail.add "closes"
    clicker.leave
    return
  if clicker.goesOn: roamer.sinceMenu = min(roamer.sinceMenu, mostVisited) # not lost at all
  if clicker.goesOn and roamer.chance.rand(mostWatchedAtOnce) > 0:
    inc roamer.watched
    doAssert roamer.watched < mostWatched, "a match does not end"
    return
  dec roamer.untilClosed
  dec roamer.clicks
  if roamer.missing.len > 0 and controls.hasShirts:
    roamer.nameTeam(clicker, controls.numbers)
  elif isTyping:
    let word = roamer.chance.sample(someWords)
    roamer.trail.add '"' & word & '"'
    clicker.enter(word)
    roamer.needsClub = false # unless they are refused, which that page says again
  elif controls.len == 0: # a match, which any key stops
    roamer.trail.add "stops"
    clicker.press
  else:
    let number = roamer.choose(controls)
    roamer.trail.add $number
    clicker.click(number)

proc begin(roamer: Roamer; clicker: Clicker; leagues: openArray[int]) =
  ## Create a game with some persons, or with nobody.
  clicker.numbers = toDeque(@[startTargets[newGameItem]] & @leagues & @[doneTarget, slot])
  clicker.words = [""].toDeque
  clicker.skipsNews = true # that somebody may not lead a country
  let first = roamer.chance.rand(mostTeams)
  for person in 1 .. roamer.chance.rand(mostPersons):
    for number in [first + person, yesTarget]: clicker.numbers.addLast number
    for name in ["Ada", "Lovelace"]: clicker.words.addLast name
  clicker.numbers.addLast doneTarget
  roamer.needsClub = false
  roamer.trail.add "creates " & $clicker.numbers

proc play(roamer: Roamer; leagues: openArray[int]) =
  ## Start the program once.
  const never = initDuration(days = 1)
  let leagues = @leagues
  let isSaved = fileExists(roamer.folder.saveOf(slot))
  let hasAutosave = fileExists(roamer.folder / "autosave")
  let isNew = not isSaved and not hasAutosave
  # If the save is the only one there is no question.
  let choice = if not hasAutosave: @[]
               elif isSaved: @[roamer.chance.sample([autosaveTarget, slot])]
               else: @[autosaveTarget]
  roamer.untilClosed = roamer.chance.rand(1 .. (if isNew: mostBegun else: mostPlayed))
  if autosaveTarget notin choice: roamer.kept = nil
  let pause = roamer.chance.sample([DurationZero, never]) # or the way back would always be short
  let autosave = newAutosave(roamer.folder / "autosave", pause = pause)
  discard roamer.folder.playWith(autosave,
    luck.Random(state: uint32(roamer.seed)),
    proc (clicker: Clicker; world: World) =
      roamer.world = world
      if isNew: roamer.begin(clicker, leagues)
      else: clicker.numbers = toDeque(@[startTargets[restoreItem]] & choice)
      clicker.decide = proc (clicker: Clicker) = roamer.act(clicker, world),
    gameFolder = roamer.gameFolder)
  roamer.checkAutosave(autosave)

proc roam*(seed, clicks: int; leagues: openArray[int]; saved: World = nil;
           gameFolder = gameFolder): Roamer =
  ## Play a new game with these leagues, or go on with a saved one. If anything goes wrong, it says
  ## what was done.
  result = Roamer(seed: seed, chance: initRand(seed), folder: newFolder(),
                  gameFolder: gameFolder, clicks: clicks)
  if saved != nil: result.folder.putGame(saved, slot, gameFolder)
  try:
    while result.clicks > 0: result.play(leagues)
  except Exception:
    let trail = result.trail[max(0, result.trail.len - shownTrail) .. ^1]
    checkpoint("seed $# (ROAM=$# does it again), leagues $#, $# clicks before the end, after: $#" %
      [$seed, $seed, $(@leagues), $result.clicks, trail.join(" ")])
    checkpoint("on the page: " & result.page.deduplicate(isSorted = true).join(" "))
    raise
