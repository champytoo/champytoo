## Closing the window and starting again has to be the same as never having stopped, wherever that
## happens. There is no original behind these games.

import std/[os, times]
import ui/[bars, letters, main_menu, start_menu]
import world/differences
import own_games, random_deals, states, suites
from player import computer, newFolder

const
  slot = 1
  clicks = 40 ## at random
  never = initDuration(days = 1)
  atOnce = DurationZero
  restoreGame = startTargets[restoreItem]

proc newDealing(seed: int): World =
  ## Several persons in the main menu, and clubs that want many players, also theirs.
  let player = restore(severalManagers)
  openMarket(seed, count = 20)(player.computer.memory)
  player.readWorld

proc newFolderWith(world: World): string =
  result = newFolder()
  result.putGame(world, slot)

proc start(folder: string; clicks: openArray[int]; words: openArray[string] = [];
           pause = atOnce; wanders = 0): Played =
  ## Start the program, do all this and close the window.
  folder.playUntilClosed(newAutosave(folder / "autosave", pause = pause), words, clicks, wanders)

proc compareCuts(seed: int; cuts: openArray[int]; pause: Duration) =
  ## Click at random, first in the talks of a day. Then do the same with the window closed and the
  ## program started again after so many clicks each time.
  let world = newDealing(seed)
  let whole = newFolderWith(world).start([restoreGame, ord(goOnItem)], pause = pause,
                                         wanders = clicks)
  let folder = newFolderWith(world)
  var done, typed = 0
  for cut in @cuts & whole.clicker.clicked.len:
    checkpoint("closed after click " & $cut)
    let part = folder.start(whole.clicker.clicked[done ..< cut],
                            whole.clicker.typed[typed .. ^1], pause)
    done = cut
    typed += part.clicker.typed.len
    if cut == whole.clicker.clicked.len:
      check part.clicker.texts[^1] == whole.clicker.texts[^1]
      check findDifference(whole.world[], part.world[]) == ""

func isAtStart(clicker: Clicker): bool = "Restore" in clicker.texts[^1]

proc beginsAnew(folder: string): bool =
  ## Does the program begin with the first menu?
  folder.start([]).clicker.isAtStart

func endsWith(all, last: seq[string]): bool =
  all.len >= last.len and all[^last.len .. ^1] == last

proc checkGoesOn(folder: string; first: Played) =
  ## Start again where the window was closed. All pages since the last quiet moment come at once.
  let again = folder.start([])
  check again.clicker.texts[^1].endsWith(first.clicker.texts[^1])
  check again.display == first.display
  check findDifference(first.world[], again.world[]) == ""

suite "the autosave of the port alone":
  test "loses nothing, wherever the window is closed":
    compareCuts(3, [2, 3, 4, 6, 11, 20, 33, clicks + 1], atOnce)
    compareCuts(2, [4, 9, 25], never) # then all is done again from the start of the game

  test "is made again when the player goes on with it and leaves at once":
    let folder = newFolderWith(newDealing(3))
    let first = folder.start([restoreGame, ord(goOnItem)], wanders = 5)
    for _ in 1 .. 2: folder.checkGoesOn(first)
    let other = newFolderWith(newDealing(3))
    let atMenu = other.start([restoreGame, ord(optionsItem), doneTarget])
    other.checkGoesOn(atMenu) # with the mouse where it was, though nothing has to be done again

  test "leaves the player's own save alone":
    let folder = newFolderWith(newDealing(3))
    let first = folder.start([restoreGame, ord(optionsItem), ord(saveItem)], pause = never)
    let (file, longAgo) = (folder.saveOf(slot), fromUnix(0))
    file.setLastModificationTime(longAgo)
    folder.checkGoesOn(first)
    check file.getLastModificationTime == longAgo
    folder.putGame(newDealing(5), slot)
    check folder.beginsAnew # it would replace a newer save

  test "is only used when it can be":
    let folder = newFolderWith(newDealing(3))
    let path = folder / "autosave"
    discard folder.start([restoreGame])
    let kept = readFile(path)
    check not folder.beginsAnew
    writeFile(path, kept[0 ..< kept.len div 2])
    check folder.beginsAnew
    writeFile(path, kept)
    let start = folder.playUntilClosed(newAutosave(path, resumes = false), [], [])
    check start.clicker.isAtStart
    check folder.beginsAnew # not wanting it once is enough
    writeFile(path, kept)
    let quitting = folder.start([ord(optionsItem), ord(saveItem), yesTarget])
    check not quitting.wasClosed
    check folder.beginsAnew

  test "goes on from the last quiet moment in another version of the program":
    let folder = newFolderWith(newDealing(3))
    let first = folder.start([restoreGame, ord(squadsItem)])
    let program = getAppFilename()
    program.setLastModificationTime(program.getLastModificationTime + never)
    let again = folder.start([])
    check not again.clicker.texts[^1].endsWith(first.clicker.texts[^1])
    check "Squad" in again.clicker.texts[^1]
    check findDifference(first.world[], again.world[]) == ""
