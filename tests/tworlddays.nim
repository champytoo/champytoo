## Whole days of a world, against those of the original alone.

import std/[options, os]
import beside, states, suites, world_days
import world/worlds except Player

const count = 2 ## days; for more, and for those of a new game, see `world_beside.nim`

proc playDays(beside: Beside) =
  for day in 1 .. count:
    checkpoint beside.days.world.game.today.get.nameOf
    beside.playDay(seesSteps = false)
  beside.days.close

suite "whole days of a world":
  for month in ["1997-11", "1998-03"]:
    test "are those of the original in the middle of a season, " & month:
      if fileExists(seasonFolder / month):
        newWorldDays(seasonFolder / month).goOnWithDays.playDays
      else: skip()
