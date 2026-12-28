## The course of matches in a world, against the original's: results, reports, tables, money, and
## the luck that is left.

import std/[options, os, sequtils, strutils]
import differences, known_runs, match_days, match_years, quick_watcher, states, suites, world_days
import host/[hosted_world, live_random]
import play/doors
import play/days/[football_year, world_year]
import original_saves/original_memory
import sim/random
import sim/competitions/rounds
import sim/matches/contests
import world/worlds
from player import close, computer

const
  withShootout = [penaltyShootout, extraTimeAndPenalties, awayGoalsAndPenalties,
                  awayGoalsAndExtraTime, suddenDeath, extraTimeAndAwayGoals]
  shootoutLuck = 4'u32 ## with which there is one with each of them

proc compareDays(month: string; daysOfMonth: Slice[int]; rule = none(AfterDraw)): int {.
    discardable.} =
  ## Play all matches of some days of a recorded month, each with this rule for draws if there is
  ## one. Returns how many had a shootout.
  let days = newWorldDays(seasonFolder / month)
  let own = days.newMatchYear
  let before = days.world.reports.len
  for day in daysOfMonth:
    days.goTo(day)
    if rule.isSome:
      days.vary(proc (memory: OriginalMemory) =
        memory.writeRandom(Random(state: shootoutLuck))
        for match in memory.matchesOf(day): memory.setRule(day, match, rule.get))
    days.prepareNotes
    days.compareStep("the matches of $1-$2".format(month, day), playMatchesAt,
                     proc () = own.perform(matchesArePlayed))
  result = days.world.reports[before .. ^1].countIt(it.match.teams[homeSide].score.shootout >= 0)
  days.close

proc playFinal(mistakes: set[OldMistake]): World =
  ## Play a final in a ground too small for its fans.
  let player = restoreFrom(seasonFolder / "1998-05")
  player.computer.memory.write(dayAt, 13'u8)
  result = player.computer.readWorld
  player.close
  result.newMatchYear(newQuickWatcher(), newDoors(), mistakes).perform(matchesArePlayed)

suite "the course of a match":
  comparedTest "is the original's":
    compareDays("1997-08", 1 .. 9)
    compareDays("1997-11", 19 .. 19) # with a derby
    compareDays("1997-11", 14 .. 14) # of national teams
    compareDays("1998-05", 13 .. 13)

  comparedTest "is the original's whatever has to happen after a draw":
    for rule in withShootout: check compareDays("1997-11", 4 .. 4, some(rule)) > 0

  test "changes with each mistake that is left out":
    let asBefore = playFinal(oldMistakes)
    for mistake in [OldMistake.foulsForOther, OldMistake.hushedCrowd]:
      check findDifference(playFinal(oldMistakes - {mistake})[], asBefore[]) != ""
