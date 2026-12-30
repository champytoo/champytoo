## A game whose clubs and people are made up, and single rules that are asked about all of them.
##
## Needs nothing of the original.

import std/[deques, options, os, random, sequtils, sets, strutils]
import helpers/[differences, displays, invented_rules, invented_worlds, lone_days, own_games,
                recordings, roaming, suites]
import app/exchange
import play/doors
import play/days/[everybody, football_year]
import sim/competitions/european_cups
import sim/managers/manager_tables
import ui/[controls, fixtures, lettering, menus, page_parts, player, search, squad]
import world/[guests, soundness]
from helpers/folders import newFolder
from sim/random as luck import nil

# --- Playing it ---
# Two months of a game whose clubs and people are made up: first nobody plays, then somebody leads
# a team.

const
  days = 60
  first = 0 ## places in lists
  visits = @[ord(squadsItem), first, nameTarget, doneTarget, ord(generalButton), doneTarget,
             ord(SquadButton.printButton), doneTarget, ord(fixturesButton),
             ord(TeamTarget.printButton), doneTarget, doneTarget, doneTarget, doneTarget]
  matches = 3
  leastSeats = 50000 ## of the ground of a final
  clicksOfWalk = 30
  leaguesOfWalks = [@[0, 1, 8], @[2, 3, 4], @[5, 6, 7]] ## by their places in the list

proc beginYear(world: World): WorldYear =
  ## The days of a world in which nobody plays.
  let display = newQuietDisplay(readGameFonts().measure)
  let doors = newDoors()
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard
  result = newPeople(world, display).newWorldYear(doors)
  result.goOnAfterStart(isSavedGame = false)

proc hasPlayed(clicker: Clicker; world: World): bool =
  let team = world.findLed
  clicker.isAtMenu and team.isSome and world.ownMatches(team.get) >= matches

suite "an invented game":
  test "goes on for two months, and every day hangs together":
    let world = newInventedWorld()
    check world.findFault == ""
    let year = world.beginYear
    for _ in 1 .. days:
      year.playDay(world)
      let fault = world.findFault
      doAssert fault == "", "on " & $world.game.today.get & fault
    let league = world.campaigns[world.game.famous[englishPremier]].tables[0]
    check league.lines.len == 20
    check league.lines.allIt(it.played > 3)

  test "has European finals on its largest ground if none is large enough":
    let world = newInventedWorld()
    var random = Random(state: 1)
    let host = world.game.chooseHost([], leastSeats, random)
    check world.game.clubs[host].capacity >= leastSeats
    for club in world.game.clubs.items.mitems: club.capacity = min(club.capacity, leastSeats div 2)
    world.game.clubs[host].capacity = leastSeats - 1
    check world.game.chooseHost([], leastSeats, random) == host

  test "is played by somebody who looks around and leads a team in its matches":
    let game = newFolder().playLeading(newGameNames, newGameClicks, hasPlayed, visits,
                                       inventedFolder)
    let club = game.world.game.clubs[game.world.findLed.get].longName
    for page in [club & " Squad", club & " Info", club & " Fixtures", "Full Time",
                 "ChampyToo cannot print."]:
      check game.clicker.findPages(page).len > 0
    check game.world.findFault == ""

  test "lets somebody click anything, whatever leagues there are":
    for seed, leagues in leaguesOfWalks:
      let walk = roam(seed, clicksOfWalk, leagues, gameFolder = inventedFolder)
      check walk.world.findFault == ""

# --- Looking around ---
# Somebody looks at all kinds of pages, and clicks nothing that is meant to change the game. Each
# time they are back at the main menu, the world has to be as it was, also what chance follows from.

type
  Onlooker = ref object
    chance: Rand
    left: int ## clicks
    before: World ## when the main menu was open last
    page: string ## what is on it
    clicked: HashSet[(string, int)] ## on which kind of page
    trail: seq[string] ## since the main menu
    kinds: HashSet[string] ## of pages
    found: string ## what is not the same any more, and what was clicked before that

const
  (firstDay, dateOnPages) = (Date(year: 1997, month: 10, day: 1), "Wed 1.10.97")
  clicksOfOnlooker = 1500
  leastKinds = 25 ## of pages that are seen
  longestTrail = 15 ## before they go back
  decisions = [ # a text of a page, and what is not clicked there
    ("Overall Reputations", @[ord(addItem), ord(resignItem), ord(holidayItem), ord(retireItem)]),
    ("Playing Skills", toSeq(ord(manage) .. ord(callUp))),
    ("Match Tactics", toSeq(shirtBoxTarget ..< nameTarget) &
                      toSeq(shirtTarget ..< ord(topicButton)) & @[ord(applyButton)]),
    ("Undo Changes", toSeq(0 ..< doneTarget)),
    ("Date >>", toSeq(ord(toBeShown) ..< ord(report))),
    ("Full Season Calendar", toSeq(ord(offeredMatch) ..< ord(offeredMatch) + daysPerPage)),
    ("Skills", @[removeTarget, appointTarget])]

proc copySettled(world: World): World =
  ## The world without what is only left over: guests who have gone, places behind a squad, and
  ## marks.
  result = World()
  result[] = world[]
  result.forgetGuests
  for club in result.game.clubs.items.mitems:
    for place in club.squadSize ..< club.squad.len: club.squad[place] = none(PlayerId)
  for player in result.game.players.items.mitems: player.isMarked = false

proc compare(onlooker: Onlooker; world: World) =
  ## At the main menu.
  let now = world.copySettled
  if onlooker.before != nil and onlooker.found == "":
    let difference = findDifference(onlooker.before[], now[])
    if difference != "": onlooker.found = difference & " after " & onlooker.trail.join(", ")
  onlooker.before = now
  onlooker.trail = @[]

proc choose(onlooker: Onlooker; clicker: Clicker): int =
  ## What to click next: rather what was not clicked yet on a page of this kind.
  let controls = clicker.exchange.readControls.mapIt(it.number)
  let kind = $controls.filterIt(it < 10 or it >= ord(topicButton))
  onlooker.kinds.incl kind
  if doneTarget in controls and
      (onlooker.trail.len > longestTrail or onlooker.chance.rand(9) == 0): return doneTarget
  var choices = controls
  for (text, targets) in decisions:
    if text in onlooker.page: choices.keepItIf(it notin targets)
  if clicker.isAtMenu: choices = toSeq(ord(competitionsItem) .. ord(boardItem))
  if choices.len == 0: return doneTarget
  let unknown = choices.filterIt((kind, it) notin onlooker.clicked)
  result = onlooker.chance.sample(if unknown.len > 0 and onlooker.chance.rand(4) > 0: unknown
                                  else: choices)
  onlooker.clicked.incl (kind, result)

proc lookAt(onlooker: Onlooker; clicker: Clicker; world: World) =
  ## Do the next thing.
  if clicker.exchange.readTyping.isTyping:
    clicker.enter("a")
    return
  let texts = clicker.texts[^1].deduplicate(isSorted = true)
  if dateOnPages in texts: onlooker.page = texts.join(" ") # otherwise a part of it has changed
  if clicker.isAtMenu:
    onlooker.compare(world)
    if onlooker.left <= 0 or onlooker.found != "":
      clicker.leave
      return
  dec onlooker.left
  let number = onlooker.choose(clicker)
  onlooker.trail.add onlooker.page[0 .. min(30, onlooker.page.high)] & ": " & $number
  clicker.click(number)

proc lookAround(world: World; kept: set[Bug]; seed = 1): Onlooker =
  ## Look at pages in a world where somebody leads a team.
  let folder = newFolder()
  folder.putGame(world, slot, inventedFolder)
  let onlooker = Onlooker(chance: initRand(seed), left: clicksOfOnlooker)
  discard folder.playWith(newAutosave(folder / "autosave"), luck.Random(state: 1),
    proc (clicker: Clicker; world: World) =
      clicker.numbers = restoring.toDeque
      clicker.decide = proc (clicker: Clicker) = onlooker.lookAt(clicker, world),
    kept = kept, gameFolder = inventedFolder)
  onlooker

suite "looking at pages":
  let world = newWorldOn(firstDay)
  world.letJoin(world.clubsOf(englishPremier)[0])

  test "changes nothing in the game":
    let onlooker = world.lookAround({})
    check onlooker.found == ""
    check onlooker.kinds.len >= leastKinds

  test "does so in the original":
    check world.lookAround({changedByLooking}).found != ""

# --- Single rules ---
# Single rules, asked about all players of the invented game, against recordings of what the
# original did with them. `rules_beside.nim` tells how to record that again when that game changes.

proc findDifferences(rule: InventedRule): string =
  ## What is not as the original left it. The first part tells enough, as the next ones follow.
  result = ""
  let recording = readRecording(ruleRecordings / $rule)
  if not recording.isOf(inventedFolder): return "it was recorded in another invented game"
  let world = newInventedWorld(ruleLeagues, kept = allBugs)
  var reading = recording.read
  for part in parts:
    world.change(rule, part)
    world.perform(rule, part)
    world.putInOrder
    let differences = reading.findDifferences(world)
    if differences.len > 0: return "part " & $part & ": " & differences.join(", ")
  doAssert reading.isOver

suite "single rules in the invented game":
  for rule in InventedRule:
    test "do the same as the original's about " & $rule: check findDifferences(rule) == ""
