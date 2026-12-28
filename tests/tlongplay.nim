## Somebody plays for weeks: the program must not take more and more memory.
##
## Needs nothing of the original.

import std/[deques, os]
import sim/random as luck
import ui/[bars, main_menu, start_menu]
import invented_worlds, own_games, own_leaders, suites
from folders import newFolder

const
  slot = 1
  restoring = [startTargets[restoreItem], slot]
  october = Date(year: 1997, month: 10, day: 1)
  viewControl = 1 ## of the page of a team
  visits = 5 ## to a team on each day
  days = 20
  settled = 5 ## days after which everything has been used once
  mostGrowth = 5_000_000 ## bytes. The copy for the autosave grows by two million.

proc measureRest(world: World): int =
  ## How many bytes are used by all but the world, which grows with its reports of matches.
  GC_fullCollect()
  let used = getOccupiedMem()
  let copy = World()
  copy[] = world[]
  used - (getOccupiedMem() - used)

proc visitTeam(clicker: Clicker) =
  ## Look at a team from the main menu, and come back.
  for number in [ord(squadsItem), viewControl, doneTarget, doneTarget]:
    clicker.numbers.addLast number

proc playDays(world: World): seq[int] =
  ## Lead a team, and look at pages on each day. Returns how much memory was used on each.
  let folder = newFolder()
  folder.putGame(world, slot, inventedFolder)
  let leader = Leader()
  var used: seq[int]
  var hasVisited = false
  discard folder.playWith(newAutosave(folder / "autosave"), luck.Random(state: 1997),
    proc (clicker: Clicker; world: World) =
      (clicker.numbers, clicker.watchesFast) = (restoring.toDeque, true)
      clicker.decide = proc (clicker: Clicker) =
        if clicker.isAtMenu:
          hasVisited = not hasVisited
          if hasVisited:
            for _ in 1 .. visits: clicker.visitTeam
            return
          clicker.texts.setLen 0 # the program does not remember these
          used.add world.measureRest
        if used.len == days: clicker.leave else: leader.lead(clicker, world),
    gameFolder = inventedFolder)
  used

suite "a long game":
  test "takes no more memory for what is over":
    let world = newWorldOn(october)
    world.letJoin(world.clubsOf(englishPremier)[0])
    let used = world.playDays
    check used.len == days
    check used[^1] - used[settled] < mostGrowth
