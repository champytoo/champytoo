## A season of England, Scotland and Germany against the original's, and into the next one. It takes
## half a minute, so other leagues are in tests of their own.

import std/os
import sim/games
import states, suites, whole_seasons

suite "the competitions of England, Scotland and Germany":
  test "go through a season and into the next":
    # By this seed, one team too many qualifies for the European Championship.
    let path = {england, scotland, germany}.seasonsFolder / "1999-07-16"
    if fileExists(path): path.playSeason(seed = 1, led = ["Arsenal", "Celtic", "England"])
    else: skip()
