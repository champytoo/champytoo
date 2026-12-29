## A season of an invented game, held against a recording of what the original did in it.
##
## If the files of that game change, it has to be recorded again, for which the original's program
## is needed. Remove the recording and `work/beside/invented-england`, and then:
##
##     tools/bin/nim c -r tests/invent.nim work/invented 1
##     cp cm9798-official/CM2E16.EXE work/invented/
##     CM9798=work/invented tools/bin/nim c -r tests/world_beside.nim england 369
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
