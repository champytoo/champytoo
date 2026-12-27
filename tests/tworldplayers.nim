## The life of the players of a world, against that in the hosted game.

import std/os
import countries, eventful_days, states, suites, world_days
import host/[guest_memory, live_fixtures, live_game]
import offices/[own_associations, own_people, own_player_days]
import sim/[fixtures, games, injuries]
from walks import arsenal, chelsea

const
  nameSquads = 0x4C400'u32
  mistakes = {forgottenPrime, markedExchanges, wrongDayForUnder21} ## that the hosted game keeps too
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  dayBeforeMatches = 19

proc compareLives(path: string; daysToSee: openArray[int]; vary: proc (memory: GuestMemory)): int =
  let days = newWorldDays(path, vary)
  let people = newPeople(days.world, days.display, mistakes)
  for day in daysToSee:
    days.goTo(day)
    result += days.compareStep("day " & $day, passDays, proc () = people.letPlayersLive)
  days.close

proc arrangeFriendly(memory: GuestMemory) =
  ## Let two clubs play each other before the season. That does not count as its beginning.
  memory.addFixture(Fixture(date: Date(year: 1997, month: 7, day: 20), teams: [arsenal, chelsea],
                            competition: memory.readGame.friendlies[0], ground: arsenal))

proc giveColds(memory: GuestMemory) =
  ## Let all who are called up be ill, so that others can catch it where they are.
  for id, player in memory.readGame.players:
    if player.callUp notin {inNationalTeam, inUnder21Team}: continue
    var ill = player
    (ill.injury, ill.daysInjured, ill.isInjuryKnown) = (cold, 5, true)
    memory.writePlayer(id, ill)

proc compareIll() =
  ## Let a day pass right after the countries have named their squads, of whom all are ill.
  let days = newWorldDays(mainMenu.makePath, proc (memory: GuestMemory) =
    memory.goTo(beforeQualifiers))
  let people = newPeople(days.world, days.display, mistakes)
  days.compareStep("the squads", nameSquads, proc () = people.letCountriesNameSquads)
  days.goTo(dayBeforeMatches)
  days.vary(giveColds)
  days.compareStep("the day", passDays, proc () = people.letPlayersLive)
  days.close

suite "the life of the players of a world":
  test "is that of the hosted game when those may play in Europe who came late":
    check compareLives(findState("1998-01"), [15, 16], varyAll) > 10
  test "is that of the hosted game while national teams play":
    check compareLives(stateFolder / "seasons" / "france-italy-spain" / "1998-06", [10],
                       varyAll) > 10
  test "is that of the hosted game when the season begins":
    check compareLives(mainMenu.makePath, [16], proc (memory: GuestMemory) =
      memory.varyAll
      memory.arrangeFriendly) > 10
  test "is that of the hosted game when somebody is ill at his country":
    compareIll()
