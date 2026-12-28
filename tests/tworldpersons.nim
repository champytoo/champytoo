## Matches in a world that somebody leads a team in, against those of the original.

import std/[sequtils]
import led_days, match_days, suites, match_leaders, walks
import original_saves/original_memory
import sim/[contests]

const (england, saudiArabia) = (ClubId(755), ClubId(754))

suite "a world's matches with people":
  test "are those of the original for a club":
    let led = playLed("1998-02", 7, @[arsenal])
    check led.seen == {low(Sight) .. high(Sight)} # also a team that cannot play, and new players

  test "are the same for a national team, and when somebody watches others":
    const (day, watched) = (6, 3)
    let led = playLed("1998-06", day, @[england], luck = 11,
                      proc (memory: OriginalMemory) = memory.setWatched(day, watched))
    check led.matches.len == 2
    check led.matches.anyIt(it.isMatchOf(england, saudiArabia))
    check led.seen >= {teamNamed, questionAsked, playerReplaced, reportSeen}
