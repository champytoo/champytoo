## Where the app looks for a copy of the game.
##
## Needs nothing of the original.

import std/os
import app/folders as app_folders
import invented_files, suites
from folders import newFolder

template whileNamed(folder: string; answer: untyped): untyped =
  ## An answer that is given while the player names a folder.
  let before = getEnv("CM9798")
  putEnv("CM9798", folder)
  try: answer
  finally: putEnv("CM9798", before)

suite "the folder of the game":
  test "is the one that the player names, also without the original's program":
    check whileNamed(inventedFolder, findGame()) == inventedFolder
  test "is no other one if the game is not in that":
    expect IOError: discard whileNamed(newFolder(), findGame())
  test "is the one that they have chosen before, as long as the game is there":
    let own = newFolder()
    whileNamed(""):
      remember(inventedFolder, own)
      check findGame(own) == inventedFolder
      remember(newFolder(), own)
      check findGame(own) != inventedFolder
  test "is not forgotten while they name another one":
    let own = newFolder()
    whileNamed("", remember(inventedFolder, own))
    whileNamed(newFolder(), remember("/games", own))
    check whileNamed("", findGame(own)) == inventedFolder
  test "has saved games of its own, unless it is the usual one":
    let usual = whileNamed("", savedGamesFolder())
    check whileNamed("/games/cm9798-official/", savedGamesFolder()) == usual
    check whileNamed("/games/invented/", savedGamesFolder()) notin [usual, ""]
