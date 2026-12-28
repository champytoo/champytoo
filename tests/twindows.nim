## Until when players may change clubs, by the port's rules and the original's.

import std/[os, sequtils]
import host/[computer, deals_bridge, processor]
import original_saves/[addresses, game_reader, original_memory]
import sim/games
import pairs, states, suites

const
  daysAhead = 14 ## the original looks as far as that
  firstYear = 1900

  countries = 30 ## enough of them, with all that have a rule of their own
  daysPerMonth = 31

proc setToday(memory: OriginalMemory; date: Date) =
  const places = [0xA4496C'u32, 0xA4496E'u32, 0xA4496F'u32]
  for i, number in [date.day, date.month, date.year - firstYear]:
    memory.write(places[i].listed, uint8(number))

proc countIntervals(computer: Computer): seq[Note] {.nimcall, gcsafe.} =
  ## Ask on some days of a month about each country, for the time that follows.
  let game = computer.memory.readGame
  var nations = game.leagues.toSeq.mapIt(it.nations[0])
  for id, club in game.clubs:
    if club.continent.isSome and nations.len < countries: nations.add id
  var today = game.today.get
  result = @[]
  for day in 1 .. daysPerMonth:
    if day mod 5 == 1:
      computer.memory.setToday(today)
      var date = today
      for ahead in 0 .. daysAhead:
        for id in nations:
          let interval = computer.call(countBidIntervalAt, {
            eax: int(id), edx: date.day, ebx: date.month, ecx: date.year - firstYear})
          result.add Note(what: game.clubs[id].englishLongName & " on " & $date & " at " & $today,
                          result: $(interval and 0xFF))
        date = date.dayAfter
    today = today.dayAfter

suite "the days between two bids":
  for month in ["1997-07", "1997-08", "1997-09", "1997-10", "1997-12", "1998-01", "1998-02",
                "1998-03", "1998-05", "1998-06", "1998-07", "1998-08"]:
    test "are the original's, " & month:
      let path = if month == "1997-07": mainMenu.makePath else: seasonFolder / month
      if fileExists(path):
        let pair = newPair(path)
        pair.doBoth(countIntervals)
        pair.close
      else: skip()
