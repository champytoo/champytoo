## The life of the players of a world, against that in the hosted game.

import std/os
import eventful_days, states, suites, world_days
import host/guest_memory
import offices/[own_people, own_player_days]

const mistakes = {forgottenPrime, markedExchanges} ## that the hosted game keeps too

proc compareLives(path: string; daysToSee: openArray[int]; vary: proc (memory: GuestMemory)): int =
  let days = newWorldDays(path, vary)
  let people = newPeople(days.world, days.display, mistakes)
  for day in daysToSee:
    days.goTo(day)
    result += days.compareStep("day " & $day, passDays, proc () = people.letPlayersLive)
  days.close

suite "the life of the players of a world":
  test "is that of the hosted game when those may play in Europe who came late":
    check compareLives(findState("1998-01"), [15, 16], varyAll) > 10
  test "is that of the hosted game while national teams play":
    check compareLives(stateFolder / "seasons" / "france-italy-spain" / "1998-06", [10],
                       varyAll) > 10
