## What the days bring to clubs, against the original.

import std/[options, os]
import host/[club_days_bridge, computer, live_game, processor]
import original_saves/[addresses, original_memory]
import sim/[deadlines, games]
import match_days, pairs, player, states, suites, walks

const
  (dayAt, monthAt, yearAt) = (0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed)
  weekdayAt = 0xA44970'u32.listed
  seasonsBegunAt = 0xA44978'u32.listed

proc setDate(memory: OriginalMemory; day, month: int; weekday: Weekday; year = 0) =
  ## Let it be another day, of the same year if nothing else is said.
  memory.write(dayAt, uint8(day))
  memory.write(monthAt, uint8(month))
  if year > 0: memory.write(yearAt, uint8(year mod 100))
  memory.write(weekdayAt, uint8(ord(weekday) + 1))

proc callFamous(memory: OriginalMemory) =
  ## Let the lower divisions of England, which are played, be those of other countries that have
  ## money from television.
  const
    (englishFirstAt, englishSecondAt, englishThirdAt) = (0xA4492B'u32, 0xA4492C'u32, 0xA4492D'u32)
    (scottishFirstAt, germanFirstAt, frenchFirstAt) = (0xA4493E'u32, 0xA44931'u32, 0xA4492E'u32)
  for (other, own) in [(scottishFirstAt, englishFirstAt), (germanFirstAt, englishSecondAt),
                       (frenchFirstAt, englishThirdAt)]:
    memory.write(other.listed, memory.read(own.listed, int8))

proc unsettle(memory: OriginalMemory) =
  ## Let every third player be as unhappy where he is as one can be.
  const leastSettled = -100
  for id, player in memory.readGame.players:
    if int(id) mod 3 > 0: continue
    var changed = player
    changed.settled = leastSettled
    memory.writePlayer(id, changed)

proc compareDay[T: State | string](snapshot: T; where: string;
                                   prepare: proc (memory: OriginalMemory); makesPlans = false) =
  ## Let the day pass for all clubs in both. Whatever there is to read is read. The port names only
  ## some of the clubs that make plans, so that the last page and the time are others.
  var pair = newPair(snapshot, prepare)
  pair.ignoresAnswers = true
  pair.begin(passDayAt, noRegisters, where)
  while pair.original.answer[].isNone: pair.press(doneControl, where & ", a message")
  if makesPlans:
    for player in [pair.original, pair.port]: player.computer.memory.clearPage
  pair.compareEverything(scratch = if makesPlans: timesOfDay else: @[])

suite "the days of clubs":
  test "bring wages, tickets and matches that nobody sees":
    for (file, day, month) in [("1997-08", 3, 8), ("1998-02", 8, 2),
                               ("1998-08", 30, 8)]:
      compareDay(seasonFolder / file, "Sunday in " & file, proc (memory: OriginalMemory) =
        memory.setDate(day, month, sunday)
        if month == 2: memory.callFamous
        if file == "1997-08": memory.unsettle
        if month == 8 and day == 30: memory.write(seasonsBegunAt, 1'u8))

  test "end the months, and begin the plans for the next season":
    for (file, day, month, weekday) in [("1997-10", 31, 10, friday), ("1998-02", 28, 2, sunday),
                                        ("1998-05", 25, 5, monday),
                                        ("1998-06", 30, 6, tuesday)]:
      compareDay(seasonFolder / file, "a day of " & file, proc (memory: OriginalMemory) =
        memory.setDate(day, month, weekday), makesPlans = month == 5)

  test "are the same with people in the game":
    compareDay(severalManagers, "several managers", proc (memory: OriginalMemory) =
      memory.setDate(31, 8, sunday))

  test "tell of the deadlines":
    var news = 0
    for (file, day, month) in [("1998-03", 26, 3), ("1998-03", 27, 3), ("1998-03", 28, 3),
                               ("1998-03", 13, 3), ("1998-05", 21, 5), ("1998-01", 30, 1),
                               ("1998-01", 1, 1)]:
      let where = file & ", " & $day & "." & $month
      var pair = newPair(seasonFolder / file, proc (memory: OriginalMemory) =
        memory.setDate(day, month, sunday) # when no club looks for players
        for human, team in [arsenal, barcelona, chelsea]: memory.appoint(team, human))
      pair.ignoresAnswers = true
      pair.begin(goShoppingAt, noRegisters, where)
      while pair.original.answer[].isNone:
        inc news
        pair.press(doneControl, where & ", news " & $news)
      pair.compareEverything
    check news == 5

  test "tell when clubs may change players again, unless the original's bug is kept":
    let player = restoreFrom(seasonFolder / "1998-05", originalOnly)
    let game = player.computer.memory.readGame
    player.close
    var changed = game
    for (country, day, month, before) in [(england, 21, 5, none(DeadlineNews)),
                                          (spain, 21, 5, none(DeadlineNews)),
                                          (spain, 1, 1, some(reopened))]:
      changed.today = some(Date(day: day, month: month, year: 1998))
      let nation = game.leagues[country].nations[0]
      check changed.findDeadlineNews(nation) == some(reopened)
      check changed.findDeadlineNews(nation, forgetsReopening = true) == before
