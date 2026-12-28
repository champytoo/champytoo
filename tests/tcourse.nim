## The course of matches by the port's rules, against the original's: result, all memory, and the
## random draws in order.

import std/[options, os]
import host/[computer, original]
import sim/[bugs, rounds]
import match_days, pairs, player, states, suites

const
  withShootout = [penaltyShootout, extraTimeAndPenalties, awayGoalsAndPenalties,
                  awayGoalsAndExtraTime, suddenDeath, extraTimeAndAwayGoals]
  shootOutAt = 0x597DC'u32

proc playDays(month: string; days: Slice[int]; rule = none(AfterDraw)): int {.discardable.} =
  ## Play all matches of some days of a recorded month, each with this rule for draws if there is
  ## one. Returns how many had a shootout.
  let pair = newPair(seasonFolder / month)
  let shootouts = new int
  pair.clearUnknowns
  pair.original.computer.onReaching(shootOutAt, proc (computer: Computer) = inc shootouts[])
  pair.doBoth(proc (computer: Computer): seq[Note] =
    result = @[]
    for day in days:
      for match in computer.memory.matchesOf(day): result.add computer.playMatch(day, match, rule))
  pair.compareEverything(scratch = timesOfDay)
  shootouts[]

proc playFinal(kept: set[Bug]): string =
  ## Play a final in a ground too small for its fans, and return how it went.
  let player = restoreFrom(seasonFolder / "1998-05", OriginalOptions(keptBugs: kept))
  let score = new string
  player.perform(proc () = score[] = player.computer.playMatch(day = 13, match = 0).result)
  score[]

suite "the course of a match":
  test "is the original's":
    playDays("1997-08", 1 .. 9)
    playDays("1997-11", 19 .. 19) # with a derby
    playDays("1997-11", 14 .. 14) # of national teams
    playDays("1998-05", 13 .. 13)

  test "is the original's whatever has to happen after a draw":
    for rule in withShootout:
      check playDays("1997-11", 4 .. 4, some(rule)) > 0

  test "changes with each bug that is fixed":
    let asBefore = playFinal(pageBugs)
    for bug in [wrongFouler, hushedCrowd]: check playFinal(pageBugs - {bug}) != asBefore
