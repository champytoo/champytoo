## How long a player is banned, and from when. `docs/CONTRIBUTING.md` follows this
## rule through the code.
##
## Needs nothing of the original.

import helpers/suites
import sim/[calendar, players]
import sim/players/bans

const
  matchDay = Date(year: 1997, month: 11, day: 1)
  twoWeeksLater = Date(year: 1997, month: 11, day: 15)

proc banned(kind: BanKind): Player =
  ## Somebody who misses three matches for his disciplinary points, since a match today.
  result = Player()
  result.ban(kind, forPoints = 3, forRedCard = 0, today = matchDay)

suite "a ban":
  test "from matches at home begins two weeks later":
    let ban = banned(domesticBan).bans[domesticBan]
    check ban.state(matchDay) == bannedLater
    check ban.state(twoWeeksLater.dayBefore) == bannedLater
    check ban.state(twoWeeksLater) == bannedNow

  test "from matches in Europe begins at once":
    check banned(europeanBan).bans[europeanBan].state(matchDay) == bannedNow

  test "is over when he has missed all matches":
    var player = banned(domesticBan)
    for match in 1 .. 3:
      check player.bans[domesticBan].state(twoWeeksLater) == bannedNow
      player.bans[domesticBan].serve
    check player.bans[domesticBan].state(twoWeeksLater) == notBanned

  test "grows with another one":
    var player = banned(domesticBan)
    player.ban(domesticBan, forPoints = 0, forRedCard = 2, today = matchDay)
    check player.bans[domesticBan].matches == 5
