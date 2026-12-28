## Playing matches of the port alone, and once more from the same world: they have to go the same
## way again, whatever the program has done before.

import std/[options, sequtils]
import sim/[calendar, teams]
import ui/start_menu
import differences, own_games, own_leaders, suites
from folders import gameFolder, newFolder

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
