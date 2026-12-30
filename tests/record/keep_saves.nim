## Keep what later versions of the program have to open.
##
##     tools/bin/nim c -r tests/record/keep_saves.nim       # after saved games got a new field
##     tools/bin/nim c -r tests/record/keep_saves.nim 0.9   # before the release of that version
##
## The first adds the new names to `tests/saves/names.txt`. The second also writes a saved game of
## the invented game to `tests/saves`. `tests/alone/toldersaves.nim` looks at both.

import std/[algorithm, os, sequtils, strutils]
import helpers/[invented_worlds, saved_names]
import world/game_store

let lines = toSeq(readFile(namesFile).splitLines) & findNew()
writeFile(namesFile, lines.filterIt(it != "").sorted.join("\n") & "\n")
if paramCount() > 0:
  let world = newWorldOn(Date(year: 1997, month: 8, day: 1))
  world.letJoin(world.clubsOf(englishPremier)[0])
  world.save("A game of " & paramStr(1), savesFolder / paramStr(1) & ".save")
