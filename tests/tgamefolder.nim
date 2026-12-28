## Where the app looks for a copy of the game.
##
## Needs nothing of the original.

import std/[options, os]
import app/folders as app_folders
import invented_files, suites
from folders import newFolder

template whileNamed(folder: string; answer: untyped): untyped =
  ## An answer that is given while the player names a folder.
  let before = getEnv("CM9798")
  putEnv("CM9798", folder)
  let given = answer
  putEnv("CM9798", before)
  given

suite "the folder of the game":
  test "is the one that the player names, also without the original's program":
    check whileNamed(inventedFolder, findGame()) == some(inventedFolder)
  test "is no other one if the game is not in that":
    check whileNamed(newFolder(), findGame()) == none(string)
  test "has saved games of its own, unless it is the usual one":
    let usual = whileNamed("", savedGamesFolder())
    check whileNamed("/games/cm9798-official/", savedGamesFolder()) == usual
    check whileNamed("/games/invented/", savedGamesFolder()) notin [usual, ""]
