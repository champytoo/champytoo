## Weeks that persons have played beside the original, played again by ChampyToo alone.

import std/os
import helpers/[person_recordings, suites]
from helpers/player import gameFolder

suite "recorded weeks of persons":
  for file in walkFiles(personFolder / "*"):
    test "are the same again in " & file.extractFilename:
      readPersonRecording(file).play(gameFolder)
