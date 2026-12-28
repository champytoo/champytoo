## The first menu of the port, before there is any game and with no copy of the original.
##
## Needs nothing of the original.

import std/[deques, os, strutils]
import app/[photos, window_display]
import io/folder_listing
import ui/[bars, folder_pages, page, start_menu]
import invented_files, own_games, suites
from folders import newFolder
from sim/random as luck import nil

const
  currentFolder = 0 ## where to begin to look for the database
  homeOnly = 0 ## if there is no folder yet
  wantedName = when defined(windows): "My [old] games" else: "My [old] games?"
  firstRow = firstRowTarget
  (englishLeague, slot, someClub, yes) = (0, 1, 1, 1)
  newGame = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yes, doneTarget]
  names = ["", "Ada", "Lovelace"]

let
  typedOnly = homeOnly + 1 + listDrives().len ## if there is no folder yet
  typedFolder = typedOnly + 1

proc playFrom(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, leaves = false,
                         gameFolder = inventedFolder).clicker

proc playWithout(clicks: seq[int]; words: seq[string] = @[];
                 gameFolder = newFolder() / "no-game"; remembered: ref string = nil): Played =
  ## Click all this without a copy of the game.
  let folder = newFolder()
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (clicks.toDeque, words.toDeque)
    clicker.leaves = true
  proc remember(folder: string) =
    if remembered != nil: remembered[] = folder
  folder.playWith(newAutosave(folder / "autosave"), luck.Random(state: 1997), prepare,
                  gameFolder = gameFolder, remember = remember)

proc playAdding(folder, source: string): Played =
  ## Hear that there are no files in a folder, put those of another one there, and begin a game.
  proc prepare(clicker: Clicker; world: World) =
    clicker.numbers = [startTargets[newGameItem], doneTarget].toDeque
    clicker.words = names.toDeque
    clicker.decide = proc (clicker: Clicker) =
      if fileExists(folder / "PLAYERS.DB1"): clicker.leave
      else:
        copyDir(source, folder)
        clicker.numbers = newGame.toDeque
        clicker.click(clicker.numbers.popFirst)
  let saves = newFolder()
  saves.playWith(newAutosave(saves / "autosave"), luck.Random(state: 1997), prepare,
                 gameFolder = folder)

proc countEnters(most: int): int =
  ## Press Enter on the first menu, up to so many times: how often was it still there for that?
  let (saves, count) = (newFolder(), new int)
  proc prepare(clicker: Clicker; world: World) =
    clicker.decide = proc (clicker: Clicker) =
      if count[] == most: clicker.leave
      else:
        inc count[]
        clicker.press
  discard saves.playWith(newAutosave(saves / "autosave"), luck.Random(state: 1997), prepare,
                         gameFolder = inventedFolder)
  count[]

suite "the first menu of the port":
  test "leads out of the program":
    let start = newFolder().playFrom([], startTargets[restoreItem], doneTarget, doneTarget)
    check start.findPages("No saved games exist").len == 1

  test "says which files a folder lacks":
    let start = newFolder().playFrom([], startTargets[changeFolderItem], currentFolder,
                                     firstRow + 1, doneTarget, doneTarget, doneTarget)
    check start.findPages("Use This Folder").len == 1
    check start.findPages("There are no files TMDATA.DB1, PLAYERS.DB1 and MGDATA.DB1").len == 1

  test "stays there when Enter is pressed":
    check countEnters(most = 2) == 2

suite "without a copy of the game":
  test "all of the first menu can be opened, and a new game says what it needs":
    var clicks: seq[int]
    for item in [newGameItem, restoreItem, deleteItem, changeFolderItem, bestManagersItem,
                 importItem]:
      clicks.add @[startTargets[item], doneTarget]
    let start = playWithout(clicks).clicker
    check start.findPages("There are no files TMDATA.DB1, PLAYERS.DB1 and MGDATA.DB1").len == 1
    check start.findPages("Choose <Change Directory>").len == 1
    check start.findPages("No saved games exist").len == 2

  test "a folder that the player goes to is used at once and remembered":
    let above = newFolder()
    let (before, wanted) = (above / "empty", above / wantedName)
    createDir(before)
    copyDir(inventedFolder, wanted)
    let remembered = new string
    let game = playWithout(@[startTargets[changeFolderItem], currentFolder, firstRow, firstRow + 2,
                             firstRow] & @newGame, @names, before, remembered)
    check remembered[] == wanted
    check game.world.game.managers.len > 0
    check game.display.photos.has(Photo(file: "gen_3.pcx"))
    check game.clicker.typed == names # and no path

  test "a folder without the game changes nothing":
    let remembered = new string
    let start = playWithout(@[startTargets[changeFolderItem], currentFolder, doneTarget,
                              doneTarget],
                            gameFolder = newFolder(), remembered = remembered)
    check start.clicker.findPages("There are no files TMDATA.DB1").len == 1
    check start.clicker.findPages("Use This Folder").len == 0
    check remembered[] == ""

  test "the player's own folder is there to begin with":
    let start = playWithout(@[startTargets[changeFolderItem], homeOnly, doneTarget, doneTarget])
    check start.clicker.findPages("Folder Above").len == 1

  test "the path can be typed, however long it is":
    let folder = newFolder() / repeat("a long name ", 9) & "of a folder"
    copyDir(inventedFolder, folder)
    let remembered = new string
    discard playWithout(@[startTargets[changeFolderItem], typedOnly, firstRow], @[folder],
                        remembered = remembered)
    check remembered[] == folder

  test "the path that is typed begins with the current one":
    let before = newFolder()
    copyDir(inventedFolder, before / "database")
    let remembered = new string
    discard playWithout(@[startTargets[changeFolderItem], typedFolder, firstRow],
                        @[DirSep & "database"], before, remembered)
    check remembered[] == before / "database"

  test "files that the player adds meanwhile are found":
    let folder = newFolder()
    let game = folder.playAdding(inventedFolder)
    check game.clicker.findPages("There are no files TMDATA.DB1").len == 1
    check game.world.game.players.len > 0
