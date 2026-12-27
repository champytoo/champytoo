## A new season of the leagues and cups by the port's rules: the same teams, days and matches as in
## the original.

import std/[options, os]
import host/[computer, guest_memory, layout, processor]
import sim/[calendar, season_days]
import sim/games except Player
import days, leagues, pairs, player, states, suites

const
  seasons = [
    # In other years, other days are holidays, and the 7th of January is a Sunday or a Saturday.
    (leagues: {france, italy, spain}, years: @[98'u8, 105]),
    (leagues: {netherlands, belgium, portugal}, years: @[100'u8]),
    (leagues: {england, scotland, germany}, years: @[105'u8])]
  yearsAt = [0xA4496F'u32.listed, 0xA44975'u32.listed] ## today's, and that of the season
  weekdayAt = 0xA44970'u32.listed ## today's, from 1
  fillInWeekdays = 0x3506C'u32

proc moveTo(player: Player; year: uint8) =
  ## Let the season begin in another year.
  let memory = player.computer.memory
  for place in yearsAt: memory.write(place, year)
  let start = seasonStart.dateIn(1900 + int(year))
  memory.write(weekdayAt, uint8(1 + ord(start.weekday)))
  player.perform(proc () = player.computer.call(fillInWeekdays, {eax: 0}))

suite "the first day of a season":
  test "gives the English leagues the same matches":
    let path = findSeasonStart()
    if path.isSome:
      let pair = newLeaguePair(path.get)
      for player in [pair.original, pair.port]: player.playDays(1)
      pair.compareLeagues
    else: skip()

  for (countries, years) in seasons:
    for year in years:
      test "gives the same matches to the leagues of " & $countries & " in the year " & $year:
        let path = countries.seasonsFolder / "1998-07-16"
        if fileExists(path):
          let pair = newLeaguePair(path)
          for player in [pair.original, pair.port]:
            player.moveTo(year)
            player.playDays(1)
          pair.compareLeagues
        else: skip()
