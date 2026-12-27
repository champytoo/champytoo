## What the days bring to the clubs of a world, against the same in the hosted game.

import std/[options, os]
import eventful_days, states, suites, world_days
import host/[guest_memory, live_game]
import sim/games
from walks import appoint, arsenal, barcelona, chelsea
import offices/[own_club_days, own_people]

const
  passDay = 0x7B000'u32
  mistakes = {forgottenPrime, markedExchanges, forgottenReopening}

proc unsettle(memory: GuestMemory) =
  ## Let people lead some clubs, and every third player be as unhappy where he is as one can be.
  const leastSettled = -100
  let game = memory.readGame
  var people = 0
  for team in [arsenal, barcelona, chelsea]:
    if game.clubs[team].manager.isNone: continue
    memory.appoint(team, people)
    inc people
  for id, player in game.players:
    if int(id) mod 3 > 0: continue
    var changed = player
    changed.settled = leastSettled
    memory.writePlayer(id, changed)

proc compareClubs(path: string; daysToSee: openArray[int]): int =
  let days = newWorldDays(path, unsettle)
  let people = newPeople(days.world, days.display, mistakes)
  for day in daysToSee:
    days.goTo(day)
    result += days.compareStep("day " & $day, passDay, proc () = people.letClubsLive)
  days.close

suite "the days of the clubs of a world":
  test "are those of the hosted game with matches that nobody sees, and at the end of a month":
    discard compareClubs(findState("1998-02"), [22, 28])
  test "are those of the hosted game when season tickets are sold":
    discard compareClubs(stateFolder / "seasons" / "netherlands-belgium-portugal" / "1997-08",
                         [31])
  test "are those of the hosted game when all plan the next season":
    discard compareClubs(stateFolder / "seasons" / "france-italy-spain" / "1998-05", [25, 31])
