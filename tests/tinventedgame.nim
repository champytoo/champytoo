## A game whose clubs and people are made up, and single rules that are asked about all of them.
##
## Needs nothing of the original.

import std/[options, os, sequtils, strutils]
import helpers/[displays, invented_rules, invented_worlds, lone_days, own_games, recordings,
                roaming, suites]
import play/doors
import play/days/[everybody, football_year]
import sim/competitions/european_cups
import sim/managers/manager_tables
import ui/[lettering, menus, page_parts, squad]
import world/soundness
from helpers/folders import newFolder

# --- Playing it ---
# Two months of a game whose clubs and people are made up: first nobody plays, then somebody leads
# a team.

const
  days = 60
  first = 0 ## places in lists
  visits = @[ord(squadsItem), first, nameTarget, doneTarget, ord(generalButton), doneTarget,
             ord(fixturesButton), doneTarget, doneTarget, doneTarget]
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
    for page in [club & " Squad", club & " Info", club & " Fixtures", "Full Time"]:
      check game.clicker.findPages(page).len > 0
    check game.world.findFault == ""

  test "lets somebody click anything, whatever leagues there are":
    for seed, leagues in leaguesOfWalks:
      let walk = roam(seed, clicksOfWalk, leagues, gameFolder = inventedFolder)
      check walk.world.findFault == ""

# --- Single rules ---
# Single rules, asked about all players of the invented game, against recordings of what the
# original did with them. `rules_beside.nim` tells how to record that again when that game changes.

proc findDifferences(rule: InventedRule): string =
  ## What is not as the original left it. The first part tells enough, as the next ones follow.
  result = ""
  let recording = readRecording(ruleRecordings / $rule)
  if not recording.isOf(inventedFolder): return "it was recorded in another invented game"
  let world = newInventedWorld(ruleLeagues, kept = pageBugs)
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
