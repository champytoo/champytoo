## Matches of two persons in a world, also with each other and what can come after a draw, against
## those of the original.

import std/[options, sequtils]
import known_runs, led_days, match_days, suites, walks
import original_saves/[fixture_reader, game_reader, original_memory]
import sim/competitions/rounds
import sim/matches/[contests, matches]

const (chelsea, everton) = (ClubId(620), ClubId(640))

proc letDecide(day: int; rule: AfterDraw): proc (memory: OriginalMemory) =
  ## What happens after a draw of the persons' teams on this day.
  return proc (memory: OriginalMemory) =
    for place, fixture in memory.readFixtures(memory.readToday.get):
      if chelsea in fixture.teams: memory.setRule(day, place, rule)

suite "a world's matches of two persons":
  comparedTest "are those of the original up to the penalties":
    let led = playLed("1998-03", 28, @[arsenal, chelsea], luck = 9,
                      letDecide(day = 28, penaltyShootout))
    check led.matches.len == 1
    check led.matches.anyIt(it.isMatchOf(arsenal, chelsea) and it.decision == awayByPenalties)

  comparedTest "are the same with extra time, for ten men":
    let led = playLed("1998-01", 18, @[chelsea, everton], luck = 12,
                      letDecide(day = 18, extraTimeAndPenalties))
    check led.matches.anyIt(it.isMatchOf(chelsea, everton) and
                            it.teams[homeSide].score.extraTime > 0)
    check led.has(dismissal)

  comparedTest "are those of the original one after the other, each at the usual speed at first":
    let led = playLed("1997-08", 30, @[arsenal, chelsea])
    check led.matches.len == 2
