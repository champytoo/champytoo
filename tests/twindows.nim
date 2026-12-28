## Until when players may change clubs, by the port's rules and the original's.

import std/[options, os, sequtils]
import host/[computer, processor]
import original_saves/[addresses, game_reader, original_memory]
import sim/games
import sim/transfers/transfer_windows
import pairs, player, states, suites

const
  countBidIntervalAt = 0x81A5C'u32
  daysAhead = 14 ## the original looks as far as that
  firstYear = 1900

  countries = 30 ## enough of them, with all that have a rule of their own
  daysPerMonth = 31

proc setToday(memory: OriginalMemory; date: Date) =
  const places = [0xA4496C'u32, 0xA4496E'u32, 0xA4496F'u32]
  for i, number in [date.day, date.month, date.year - firstYear]:
    memory.write(places[i].listed, uint8(number))

proc compareIntervals(computer: Computer) =
  ## Ask on some days of a month about each country, for the time that follows.
  var game = computer.memory.readGame
  var nations = game.leagues.toSeq.mapIt(it.nations[0])
  for id, club in game.clubs:
    if club.continent.isSome and nations.len < countries: nations.add id
  var today = game.today.get
  for day in 1 .. daysPerMonth:
    if day mod 5 == 1:
      computer.memory.setToday(today)
      var date = today
      for ahead in 0 .. daysAhead:
        for id in nations:
          let interval = computer.call(countBidIntervalAt, {
            eax: int(id), edx: date.day, ebx: date.month, ecx: date.year - firstYear})
          let found = game.countBidInterval(id, date, today)
          if (interval and 0xFF) != found:
            raise newException(Mismatch, game.clubs[id].englishLongName & " on " & $date & " at " &
                               $today & ": " & $found & " days, not " & $(interval and 0xFF))
        date = date.dayAfter
    today = today.dayAfter

proc compareMonth(path: string) =
  let start = restoreFrom(path, originalOnly)
  start.perform(proc () = compareIntervals(start.computer))
  start.close

suite "the days between two bids":
  for month in ["1997-07", "1997-08", "1997-09", "1997-10", "1997-12", "1998-01", "1998-02",
                "1998-03", "1998-05", "1998-06", "1998-07", "1998-08"]:
    test "are the original's, " & month:
      let path = if month == "1997-07": mainMenu.makePath else: seasonFolder / month
      if fileExists(path): compareMonth(path) else: skip()
