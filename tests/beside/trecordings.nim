## Whole seasons of worlds without the original, held against recordings of what it did in them. All
## are played at the same time.

import std/os
import helpers/[recordings, suites]
from helpers/folders import gameFolder

suite "a recorded season":
  let replays = playAll(recordingFolder, gameFolder)
  for replay in replays:
    test "is played as by the original in " & replay.file.extractFilename:
      check replay.problem == ""
  test "is compared by every kind of value that it has, under the names of today":
    for replay in replays: check replay.gone == removed
