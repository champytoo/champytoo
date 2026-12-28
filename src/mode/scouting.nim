## What a team can learn of players that it may want, and do about them, beyond what is in `sim/`.
##
## `src/offices/` does all this; in the tests the original can.

import std/options
import ../sim/[games, search]

type Scouting* = ref object of RootObj
  team*: ClubId ## for whom all is asked and done

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to be asked")

method readGame*(scouting: Scouting): Game {.base, gcsafe.} =
  ## The game as it is now.
  fail()

method estimateValue*(scouting: Scouting; player: PlayerId): float {.base, gcsafe.} =
  ## What the team thinks that he is worth, in pounds; 0 if he is free.
  fail()

method isAvailable*(scouting: Scouting; player: PlayerId): bool {.base, gcsafe.} =
  ## Can the team have him at all?
  fail()

method wouldCome*(scouting: Scouting; player: PlayerId): bool {.base, gcsafe.} =
  ## Is he interested?
  fail()

method advise*(scouting: Scouting; scout: int; player: PlayerId): Option[Advice] {.base, gcsafe.} =
  ## What one of the scouts says; none if he is against the player.
  fail()

method findStanding*(scouting: Scouting; player: PlayerId): Standing {.base, gcsafe.} = fail()

method countFunds*(scouting: Scouting): float {.base, gcsafe.} =
  ## How much the team can spend.
  fail()

method hireScout*(scouting: Scouting; scout: int) {.base, gcsafe.} =
  ## Put another one in the place of a scout.
  fail()

method takeOffShortlist*(scouting: Scouting; player: PlayerId) {.base, gcsafe.} = fail()

method recall*(scouting: Scouting): Option[Criteria] {.base, gcsafe.} =
  ## The criteria of the last search, if there was one since the program began.
  fail()

method remember*(scouting: Scouting; criteria: Criteria) {.base, gcsafe.} =
  ## Keep the criteria for the next search.
  fail()
