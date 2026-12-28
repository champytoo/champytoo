## The domestic cups by the port's rules: from the first draw to the last, the same teams meet on
## the same days as in the original, and the same people hear of it.

import std/os
import host/[computer, cups_bridge, live_tables]
import original_saves/[game_reader, original_memory]
import sim/[british_cups, super_cups]
import sim/games except Player
import cup_days, leagues, pairs, player, states, suites

const
  seasons = [{france, italy, spain}, {netherlands, belgium, portugal},
             {england, scotland, germany}]

proc winBoth(memory: OriginalMemory; league, cup: CompetitionId) =
  ## Let the champions have won the cup too, with a runner-up in the league that no order of the
  ## clubs would name.
  memory.setLastFinal(cup, winner = memory.readLastFinal(league)[0])
  memory.setLastFinal(league, second = memory.readTable(league).lines[^1].club)

proc sendToEurope(memory: OriginalMemory; division: FamousCompetition) =
  ## Let a club of a lower division play in a European cup, which matters to two cups in England.
  let game = memory.readGame
  let cup = game.famous[uefaCup]
  memory.writeEntrants(cup, memory.readEntrants(cup) &
                            memory.readTable(game.famous[division]).lines[0].club)

suite "domestic cups":
  for countries in seasons:
    test "are drawn the same for " & $countries:
      let path = countries.seasonsFolder / "1998-07-16"
      if fileExists(path):
        let pair = newLeaguePair(path)
        if england in countries:
          for player in [pair.original, pair.port]:
            player.computer.memory.sendToEurope(englishThird)
        for i, (address, plan) in cupRoutines:
          if plan.country in countries: pair.playCup(address, plan, seed = i + 1)
        if england in countries:
          pair.playCup(leagueCupAt, planLeagueCup(inEurope = 0), seed = 1)
        pair.compareLeagues
      else: skip()

  for countries in seasons:
    test "open the season with the same super cups in " & $countries:
      let path = countries.seasonsFolder / "1998-07-16"
      if fileExists(path):
        for hasDouble in [false, true]:
          let pair = newLeaguePair(path)
          let game = pair.original.computer.memory.readGame
          for player in [pair.original, pair.port]:
            player.computer.memory.setToday(seasonStart.dateIn(game.season))
          for (address, cup) in superCupRoutines:
            let plan = cup.superCupFor(game.season)
            if plan.country notin countries: continue
            if hasDouble:
              for player in [pair.original, pair.port]:
                player.computer.memory.winBoth(game.famous[plan.league],
                                               game.famous[plan.nationalCup])
            pair.goThrough(address, $cup & (if hasDouble: " after a double" else: ""))
          pair.compareLeagues
      else: skip()
