## The start of a season by the port's rules against the original's.

import std/os
import host/[computer, guest_memory, layout, live_game, season_start_bridge]
import sim/games except Player
import countries, pairs, states, suites, player

const
  pointsAt = [0x1F'u32, 0x23]
  # The career of the last player, which the original read only to forget it.
  lastCareer = @[(0x19DB78'u32, 0x2D0)]
  # What the C library remembers of what the original prints for its makers: first where the next
  # line goes to.
  printedAt = 0xF6C66'u32
  (printedSize, longestLine) = (26, 14)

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
      let lineAt = pair.port.computer.memory.read(printedAt.listed, Address)
      let printed = @[(printedAt, printedSize), (lineAt.toListed, longestLine)]
      pair.begin(startSeasonAt, [], "the title")
      pair.compareEverything(pointerScratch & lastCareer & printed)
