## Seasons of an invented game, held against recordings of what the original did in them. Together
## they have the leagues of all countries.
##
## If the files of that game change, they have to be recorded again, for which the original's
## program is needed. Remove the recordings and all of `work/beside/invented-*`, and then:
##
##     tools/bin/nim c -r tests/invent.nim work/invented 1
##     cp cm9798-official/CM2E16.EXE work/invented/
##     CM9798=work/invented tools/bin/nim c -r tests/world_beside.nim england 369
##
## and the last line once more for each of the others. The leagues of a game are its name.
##
## Needs nothing of the original.

import std/os
import helpers/[invented_worlds, recordings, suites]

suite "a recorded season of an invented game":
  let replays = playAll(inventedRecordings, inventedFolder)
  test "is there":
    check replays.len > 0
  for replay in replays:
    test "is played as by the original in " & replay.file.extractFilename:
      check replay.problem == ""
    test "is compared by every kind of value that it has in " & replay.file.extractFilename:
      check replay.gone.len == 0
