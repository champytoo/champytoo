## The first menu of the port, before there is any game and with no copy of the original.
##
## Needs nothing of the original.

import std/[deques, os, strutils]
import app/[photos, window_display]
import ui/[bars, folder_answer, start_menu]
import invented_files, own_games, suites
from folders import newFolder
from sim/random as luck import nil

const
  lastLetterAway = "\b"
  (englishLeague, slot, someClub, yes) = (0, 1, 1, 1)
  newGame = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yes, doneTarget]
  names = ["", "Ada", "Lovelace"]

proc playFrom(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, leaves = false,
                         gameFolder = inventedFolder).clicker

proc playWithout(clicks: seq[int]; answers: seq[FolderAnswer] = @[]; words: seq[string] = @[];
                 gameFolder = newFolder() / "no-game"; remembered: ref string = nil): Played =
  ## Click all this without a copy of the game, and give these answers when the system asks for one.
  let folder = newFolder()
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (clicks.toDeque, words.toDeque)
    clicker.folders = answers.toDeque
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

  test "only creates a game from a folder that has the files for it":
    let start = newFolder().playFrom([lastLetterAway], startTargets[changeFolderItem], doneTarget,
                                     doneTarget)
    check start.findPages("There are no files TMDATA.DB1, PLAYERS.DB1 and MGDATA.DB1").len == 1

  test "stays there when Enter is pressed":
    check countEnters(most = 2) == 2

suite "without a copy of the game":
  test "all of the first menu can be opened, and a new game says what it needs":
    var clicks: seq[int]
    for item in [newGameItem, restoreItem, deleteItem, bestManagersItem, importItem]:
      clicks.add @[startTargets[item], doneTarget]
    let start = playWithout(clicks).clicker
    check start.findPages("There are no files TMDATA.DB1, PLAYERS.DB1 and MGDATA.DB1").len == 1
    check start.findPages("Choose <Change Directory>").len == 1
    check start.findPages("No saved games exist").len == 2

  test "a folder that the player chooses is used at once and remembered":
    let remembered = new string
    let game = playWithout(startTargets[changeFolderItem] & @newGame, @[chosen(inventedFolder)],
                           @names, remembered = remembered)
    check remembered[] == inventedFolder
    check game.world.game.managers.len > 0
    check game.display.photos.current != ""
    check game.clicker.typed == names # and no path

  test "a folder can have any signs in its name":
    let folder = newFolder() / "My [old] games?"
    copyDir(inventedFolder, folder)
    let game = playWithout(startTargets[changeFolderItem] & @newGame, @[chosen(folder)], @names)
    check game.world.game.managers.len > 0

  test "a folder without the game changes nothing":
    let remembered = new string
    let start = playWithout(@[startTargets[changeFolderItem], doneTarget], @[chosen(newFolder())],
                            remembered = remembered)
    check start.clicker.findPages("There are no files TMDATA.DB1").len == 1
    check remembered[] == ""

  test "the player can change their mind about the folder":
    let item = startTargets[changeFolderItem]
    let start = playWithout(@[item, startTargets[restoreItem], doneTarget],
                            @[FolderAnswer(kind: noFolder)])
    check start.clicker.typed.len == 0
    check start.clicker.findPages("No saved games exist").len == 1

  test "the path is typed where the system has no dialog, however long it is":
    let folder = newFolder() / repeat("a long name ", 9) & "of a folder"
    copyDir(inventedFolder, folder)
    let remembered = new string
    let before = newFolder() / "no-game"
    discard playWithout(@[startTargets[changeFolderItem]], @[FolderAnswer(kind: noDialog)],
                        @[repeat('\b', before.len) & folder], before, remembered)
    check remembered[] == folder

  test "files that the player adds meanwhile are found":
    let folder = newFolder()
    let game = folder.playAdding(inventedFolder)
    check game.clicker.findPages("There are no files TMDATA.DB1").len == 1
    check game.world.game.players.len > 0
