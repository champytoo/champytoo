## The competitions of a world against those of the hosted game, day after day: the same draws,
## matches and tables, the same news, and the same luck.

import std/os
import sim/games except Player
import competition_offices, fixture_walks, states, suites
from host/guest_memory import GuestMemory
from host/live_game import countPlayers, readPlayer, writePlayer

const stretches = [
  # From the first day of a season until some clubs are certain to go down.
  (leagues: {france, italy, spain}, snapshot: "1998-07-16", days: 280,
   led: ["Juventus", "Barcelona", "Italy"]),
  (leagues: {netherlands, belgium, portugal}, snapshot: "2000-07-16", days: 270,
   led: ["Ajax", "Anderlecht", "Belgium"]),
  (leagues: {england, scotland, germany}, snapshot: "1999-07-16", days: 285,
   led: ["Arsenal", "Celtic", "England"]),
  # Until the last matches for the places in the World Cup of 1998.
  (leagues: {england}, snapshot: "1997-10", days: 75, led: ["Arsenal", "Leeds", "England"]),
  # A World Cup and a European Championship.
  (leagues: {france, italy, spain}, snapshot: "1998-06", days: 40,
   led: ["Juventus", "Barcelona", "Italy"]),
  (leagues: {england, scotland, germany}, snapshot: "2000-06", days: 40,
   led: ["Arsenal", "Celtic", "England"])]

const
  fewestPages = 8
  firstDays = ["1998-07-16", "1999-07-16", "2000-07-16"]
    ## Before the competitions have done anything; later ones are from after that.
  capsStep = 40

proc addCaps(memory: GuestMemory) =
  ## Some players have played for their countries, which is forgotten when new qualifiers begin.
  for number in countup(0, memory.countPlayers - 1, capsStep):
    var player = memory.readPlayer(PlayerId(number))
    player.nationalSeason.games = 3
    memory.writePlayer(PlayerId(number), player)

suite "the competition office of a world":
  for (countries, snapshot, days, led) in stretches:
    test "goes through " & $days & " days from " & snapshot & " on with " & $countries:
      let path = (if countries == {england}: seasonFolder else: countries.seasonsFolder) / snapshot
      if fileExists(path):
        let people = led
        let contest = newContest(path, prepare = proc (memory: GuestMemory) =
          memory.employ(people)
          memory.addCaps)
        if snapshot notin firstDays: contest.finishDay
        contest.playDays(days, compareEach = 30)
        contest.compare("the end")
        check contest.pagesRead >= fewestPages
        contest.close
      else: skip()
