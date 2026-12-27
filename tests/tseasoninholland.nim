## A season of the Netherlands, Belgium and Portugal against the original's, and into the next one.
## It takes half a minute, so other leagues are in tests of their own.

import std/os
import sim/games
import states, suites, whole_seasons

suite "the competitions of the Netherlands, Belgium and Portugal":
  test "go through a season and into the next":
    # By this seed, one of the clubs in the Dutch playoffs stays up, one goes up and one goes down.
    let path = {netherlands, belgium, portugal}.seasonsFolder / "2000-07-16"
    if fileExists(path): path.playSeason(seed = 1, led = ["Ajax", "Anderlecht", "Belgium"])
    else: skip()
