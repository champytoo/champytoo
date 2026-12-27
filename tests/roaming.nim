## Somebody who plays the port alone, clicks anything, and closes the window and opens it again.
##
## All of it follows from one number, so that whatever goes wrong can be done again.

import std/[algorithm, deques, os, random, sequtils, strutils, times]
import app/exchange
import ui/[bars, controls, letters, main_menu, squad, start_menu]
import own_games, suites
from player import newFolder
from sim/random as luck import nil

type
  Roamer* = ref object
    seed: int
    chance: Rand
    folder: string
    clicks: int ## still to come, and then only those that lead back to the main menu
    sinceMenu: int ## clicks since the main menu was open
    missing: seq[int] ## shirts that need another wearer before the next match
    watched: int ## how often since then somebody has only looked at a match
    needsClub: bool ## Nobody plays, so somebody has to choose a club to get back there.
    untilClosed: int ## clicks before the window is closed
    trail: seq[string] ## what was done
    world*: World ## as it is now

const
  slot = 1
  mostVisited = 15 ## clicks on one way through the pages, before it leads back
  mostBack = 400 ## clicks that the way back can take: there can be much news, and matches
  mostTeams = 7 ## of those on the page to choose from; behind them there may be countries
  mostPersons = 2
  mostWatchedAtOnce = 30 ## looks at a match on average, before a click stops it
  mostPlayed = 60 ## clicks until the window is closed
  mostWatched = 30_000 ## times that somebody looks at matches on one way, about 2000 for each
  mostBegun = 10 ## the same for a new game, whose first day has much to do
  shownTrail = 60
  teamSize = 16
  someWords = ["", "7", "Ada", "9999999", "ar"]
  menuItems = toSeq(ord(low(MainItem)) .. ord(high(MainItem)))

func numbers(controls: seq[Control]): seq[int] = controls.mapIt(it.number).sorted

func isMainMenu(controls: seq[Control]): bool = controls.numbers == menuItems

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
  ## No. 5." or that there are too few.
  if "selected" notin page: return
  let place = page.find("No.")
  roamer.missing = if place >= 0: @[page[place + 2].strip(chars = {'.'}).parseInt]
                   else: toSeq(1 .. teamSize)

proc nameTeam(roamer: Roamer; clicker: Clicker; controls: seq[int]) =
  ## Drag the shirts that need a wearer onto players, whoever they are.
  var rows = controls.filterIt(it < nameTarget)
  roamer.chance.shuffle(rows)
  for i, shirt in roamer.missing:
    if i < rows.len: clicker.drag(shirtTarget + shirt - 1, rows[i])
  roamer.trail.add "names " & $roamer.missing
  roamer.missing = @[]

proc act(roamer: Roamer; clicker: Clicker; world: World) =
  ## Look at the page, and do something.
  let (page, isTyping) = (clicker.texts[^1], clicker.exchange.readTyping.isTyping)
  let controls = clicker.exchange.readControls
  if "No Participants" in page: roamer.needsClub = true
  roamer.noteMissing(page)
  if roamer.untilClosed == 0 or roamer.clicks <= 0 and controls.isMainMenu:
    roamer.trail.add "closes"
    clicker.leave
    return
  if clicker.goesOn and roamer.chance.rand(mostWatchedAtOnce) > 0:
    inc roamer.watched
    doAssert roamer.watched < mostWatched, "a match does not end"
    return
  dec roamer.untilClosed
  dec roamer.clicks
  if roamer.missing.len > 0 and shirtTarget in controls.numbers:
    roamer.nameTeam(clicker, controls.numbers)
  elif isTyping:
    let word = roamer.chance.sample(someWords)
    roamer.trail.add '"' & word & '"'
    clicker.enter(word)
    roamer.needsClub = false # unless they are refused, which that page says again
  else:
    let number = roamer.choose(controls)
    roamer.trail.add $number
    clicker.click(number)

proc begin(roamer: Roamer; clicker: Clicker; leagues: openArray[int]) =
  ## Create a game with some persons, or with nobody.
  clicker.numbers = toDeque(@[startTargets[newGameItem]] & @leagues & @[doneTarget, slot])
  clicker.words = [""].toDeque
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
  # Without another choice there is no question.
  let choice = if isSaved and hasAutosave: @[roamer.chance.sample([autosaveTarget, slot])]
               else: @[]
  roamer.untilClosed = roamer.chance.rand(1 .. (if isNew: mostBegun else: mostPlayed))
  let pause = roamer.chance.sample([DurationZero, never]) # or the way back would always be short
  let played = roamer.folder.playWith(
    newAutosave(roamer.folder / "autosave", pause = pause),
    luck.Random(state: uint32(roamer.seed)),
    proc (clicker: Clicker; world: World) =
      roamer.world = world
      if isNew: roamer.begin(clicker, leagues)
      else: clicker.numbers = toDeque(@[startTargets[restoreItem]] & choice)
      clicker.decide = proc (clicker: Clicker) = roamer.act(clicker, world))
  if not played.wasClosed: roamer.trail.add "quits"

proc roam*(seed, clicks: int; leagues: openArray[int]; saved: World = nil): Roamer =
  ## Play a new game with these leagues, or go on with a saved one. If anything goes wrong, it says
  ## what was done.
  result = Roamer(seed: seed, chance: initRand(seed), folder: newFolder(), clicks: clicks)
  if saved != nil: result.folder.putGame(saved, slot)
  try:
    while result.clicks > 0: result.play(leagues)
  except Exception:
    let trail = result.trail[max(0, result.trail.len - shownTrail) .. ^1]
    checkpoint("seed $# (ROAM=$# does it again), leagues $#, $# clicks before the end, after: $#" %
      [$seed, $seed, $(@leagues), $result.clicks, trail.join(" ")])
    raise
