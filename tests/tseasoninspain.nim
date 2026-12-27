## A season of France, Italy and Spain against the original's, and into the next one. It takes
## half a minute, so other leagues are in tests of their own.

import std/os
import sim/games
import states, suites, whole_seasons

suite "the competitions of France, Italy and Spain":
  test "go through a season and into the next":
    # By this seed, Spain has reserves in a place to go up, and in the division that their first
    # team goes down to.
    let path = {france, italy, spain}.seasonsFolder / "1998-07-16"
    if fileExists(path): path.playSeason(seed = 26, led = ["Juventus", "Barcelona", "Italy"])
    else: skip()
