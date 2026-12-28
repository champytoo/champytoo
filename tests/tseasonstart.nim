## The start of a season by the port's rules against the original's.

import std/os
import host/season_start_bridge
import original_saves/[guest_memory, live_game]
import sim/games except Player
import countries, pairs, states, suites

const
  pointsAt = [0x1F'u32, 0x23]
  # The career of the last which the original read only to forget it.
  lastCareer = @[(0x19DB78'u32, 0x2D0)]

proc givePoints(memory: GuestMemory) =
  ## Let each manager have points of both kinds.
  for number in 0 ..< memory.countManagers:
    for start in pointsAt:
      memory.write(ManagerId(number).placeOf.address + start, int32(number + 9))

suite "the start of a season":
  test "leaves everything as in the original":
    for (state, seasons) in {mainMenu.makePath: 1, mainMenu.makePath: 2,
                             seasonFolder / "1998-05": 2}:
      var pair = newPair(state, proc (memory: GuestMemory) =
        memory.givePoints
        if seasons == 1: memory.leadCountry
        memory.write(0x1A44978'u32, uint8(seasons)))
      pair.ignoresAnswers = true
      pair.goTo(Date(year: 1998, month: 7, day: 16))
      pair.begin(startSeasonAt, [], "the title")
      pair.compareEverything(pointerScratch & lastCareer)
