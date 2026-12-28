## The first menu of the port, before there is any game.
##
## Needs nothing of the original.

import std/os
import ui/[bars, start_menu]
import invented_files, own_games, suites
from folders import newFolder

const lastLetterAway = "\b"

proc playFrom(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, leaves = false,
                         gameFolder = inventedFolder).clicker

suite "the first menu of the port":
  test "leads out of the program":
    let start = newFolder().playFrom([], startTargets[restoreItem], doneTarget, doneTarget)
    check start.findPages("No saved games exist").len == 1

  test "only creates a game from a folder that has the files for it":
    let start = newFolder().playFrom([lastLetterAway], startTargets[changeFolderItem], doneTarget,
                                 doneTarget)
    check start.findPages("The files of the game are not in").len == 1
