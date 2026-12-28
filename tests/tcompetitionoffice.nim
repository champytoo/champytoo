## The competitions of a world against those of the hosted game, day after day: the same draws,
## matches and tables, the same news, and the same luck.

import std/os
import sim/games except Player
import competition_offices, fixture_walks, states, suites
from original_saves/original_memory import OriginalMemory

const stretches = [
  # Until the last matches for the places in the World Cup of 1998.
  (leagues: {england}, snapshot: "1997-10", days: 75, led: ["Arsenal", "Leeds", "England"]),
  # A World Cup and a European Championship.
  (leagues: {france, italy, spain}, snapshot: "1998-06", days: 40,
   led: ["Juventus", "Barcelona", "Italy"]),
  (leagues: {england, scotland, germany}, snapshot: "2000-06", days: 40,
   led: ["Arsenal", "Celtic", "England"])]

const fewestPages = 8

suite "the competition office of a world":
  for (countries, snapshot, days, led) in stretches:
    test "goes through " & $days & " days from " & snapshot & " on with " & $countries:
      let path = (if countries == {england}: seasonFolder else: countries.seasonsFolder) / snapshot
      if fileExists(path):
        let people = led
        let contest = newContest(path, prepare = proc (memory: OriginalMemory) =
          memory.employ(people)
          memory.addCaps)
        contest.finishDay
        contest.playDays(days, compareEach = 30)
        contest.compare("the end")
        check contest.pagesRead >= fewestPages
        contest.close
      else: skip()
