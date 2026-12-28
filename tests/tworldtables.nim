## Tables of leagues that chance has filled in, close to the end of the season: a world says
## the same about them as the original, and does the same with the clubs.

import std/os
import filled_tables, fixture_walks, known_runs, made_up_seasons, other_seasons, states, suites
import original_saves/original_memory
import sim/games except Player

const
  lateDay = Date(year: 1998, month: 5, day: 9)
  seasons = [
    (leagues: {france, italy, spain}, led: @["Juventus", "Barcelona", "Monaco"]),
    (leagues: {netherlands, belgium, portugal}, led: @["Ajax", "Genk", "Sporting Lisbon"]),
    (leagues: {england, scotland, germany}, led: @["Arsenal", "Celtic", "Dortmund"])]
  otherTables = 4 ## of which every second one is of the last day

suite "tables of leagues":
  comparedTest "bring people the same news before the end":
    for seed in 1 .. otherTables:
      let table = seed
      newMadeUpSeason(severalManagers.makePath, seed, prepare = proc (memory: OriginalMemory) =
        memory.setToday(lateDay)
        memory.fillIn(table, isOver = table mod 2 == 0)).settleTables

  for (leagues, led) in seasons:
    comparedTest "settle the same in the leagues of " & $leagues:
      let path = leagues.seasonsFolder / "1998-06"
      if fileExists(path):
        for seed in 1 .. otherTables:
          let (table, clubs) = (seed, led)
          newMadeUpSeason(path, seed, prepare = proc (memory: OriginalMemory) =
            memory.employ(clubs)
            memory.hearNews
            memory.fillIn(table, isOver = table mod 2 == 0)).settleTables
      else: skip()
