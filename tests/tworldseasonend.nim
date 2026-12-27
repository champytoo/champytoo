## The end of a season in a world, against the hosted game.

import std/[options, os]
import host/[computer, guest_memory, live_game, processor, stand_ins]
import offices/[own_people, own_season_end]
import season_ends, states, suites, world_days
from walks import appoint, brentford, chelsea

const
  endSeason = 0x46F38'u32
  (restartRandom, showProgress) = (0x1E358'u32, 0x184E4'u32)
  everydayPrices = 1.0
  oldMistakes = {forgottenPrime, strangersSkills}

proc clearSpareRecord(memory: GuestMemory) =
  ## The original takes the skills of a new manager from the record behind the last player. What is
  ## left there from earlier is not in a world.
  let (place, size) = PlayerId(memory.countPlayers).placeOf
  zeroMem(memory.place(place, size), size)

proc compareEnd(path: string; prepare: proc (memory: GuestMemory) = nil): int {.discardable.} =
  ## Returns how many pages there were. Here the clock does not change the luck of the hosted game
  ## when somebody gets a name, and there is no bar for how far the work is.
  let days = newWorldDays(path, proc (memory: GuestMemory) =
    memory.clearSpareRecord
    if prepare != nil: memory.prepare)
  for routine in [restartRandom, showProgress]:
    days.hosted.standInFor(routine, proc (computer: Computer; registers: Registers): int32 = 0)
  let people = newPeople(days.world, days.display, oldMistakes)
  result = days.compareStep("the end of the season", endSeason, proc () = people.endSeason)
  days.close

suite "the end of a season in a world":
  test "is that of the hosted game when nobody plays":
    if findSeasonEnd().isNone: skip()
    else: compareEnd(findSeasonEnd().get)

  test "is that of the hosted game when people play":
    check compareEnd(seasonFolder / "1998-06", proc (memory: GuestMemory) =
      memory.varyManagers(seasonsBegun = 3)
      memory.varyClubs(everydayPrices)
      memory.appoint(chelsea, 0)
      memory.appoint(brentford, 1)) > 5

  test "is that of the hosted game with other leagues":
    let path = {netherlands, belgium, portugal}.seasonsFolder / "1998-07"
    if not fileExists(path): skip()
    else: compareEnd(path, proc (memory: GuestMemory) = memory.varyManagers(seasonsBegun = 1))
