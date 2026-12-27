## The first matches of a team that a person leads in a game of the port alone. From the same world
## a match has to go the same way again, whatever the program has done before.

import std/[options, os, sequtils]
import sim/[calendar, teams]
import ui/[bars, letters, start_menu]
import world/differences
import own_games, own_leaders, states, suites, walks
from player import computer, newFolder

const
  (englishLeague, slot, astonVilla) = (0, 1, 1) ## places in lists
  creation = [startTargets[newGameItem], englishLeague, doneTarget, slot, astonVilla, yesTarget,
              doneTarget]
  names = ["", "Ada", "Lovelace"]
  restoring = [startTargets[restoreItem], slot]
  seenMatches = 4

type IsDone = proc (world: World): bool {.nimcall, gcsafe.} ## so that it can remember nothing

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

proc playFirst(folder: string; words: openArray[string]; clicks: openArray[int];
               before: World; isDone: IsDone; isWatching = false): Played =
  ## Play until this is so. `before` becomes the world as it was in the main menu before that.
  var last = World()
  folder.playLeading(words, clicks, proc (clicker: Clicker; world: World): bool =
    if not clicker.isAtMenu: return false
    if isWatching: world.askToSee
    result = world.isDone
    if result: before[] = last[]
    else: last[] = world[])

proc playAgain(world: World; isDone: IsDone; isWatching = false): Played =
  ## Load this world in a program that has just begun, and play what is left.
  let folder = newFolder()
  folder.putGame(world, slot)
  folder.playLeading([], restoring,
    proc (clicker: Clicker; world: World): bool =
      if clicker.isAtMenu and isWatching: world.askToSee
      clicker.isAtMenu and world.isDone)

proc compare(first, again: Played; before: World) =
  ## Everything has to be the same but for the date of the last save.
  check first.wasClosed and again.wasClosed
  check first.world.reports.len > before.reports.len
  first.world.lastSave = again.world.lastSave
  check findDifference(first.world[], again.world[]) == ""

func hasPlayedTwice(world: World): bool =
  let team = world.findLed
  team.isSome and world.ownMatches(team.get) == 2

func countSeen(world: World): int = world.reports.countIt(it.match.showing == wholeMatch)

func hasSeen(world: World): bool = world.countSeen >= seenMatches

suite "matches of the port alone":
  test "go the same way again from the same world":
    let before = World()
    let first = newFolder().playFirst(names, creation, before, hasPlayedTwice)
    first.compare(before.playAgain(hasPlayedTwice), before)

  test "do so too when somebody watches the matches of others":
    let (player, before, folder) = (restoreFrom(seasonFolder / "1997-12"), World(), newFolder())
    player.computer.memory.appoint(arsenal, 0)
    folder.putGame(player.readWorld, slot)
    let first = folder.playFirst([], restoring, before, hasSeen, isWatching = true)
    first.compare(before.playAgain(hasSeen, isWatching = true), before)
