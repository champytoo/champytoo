## The national squads of a world, against those of the hosted game.

import std/os
import countries, states, suites, world_days
import host/guest_memory
import offices/[own_associations, own_people]
import sim/games

const
  visitCountries = 0x4C400'u32
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  daysToSee = 3

proc compareSquads(path: string; start: Date; prepare: proc (memory: GuestMemory) = nil): int =
  ## Let some days bring nothing but national squads, from which some withdraw.
  let days = newWorldDays(path, prepare)
  let people = newPeople(days.world, days.display, {wrongDayForUnder21})
  var date = start
  for day in 1 .. daysToSee:
    days.vary(proc (memory: GuestMemory) =
      if day > 1: memory.withdrawSome
      memory.goTo(date))
    result += days.compareStep("day " & $day, visitCountries, proc () =
      people.letCountriesNameSquads)
    date = date.dayAfter
  days.close

suite "the national squads of a world":
  test "are those of the hosted game when nobody plays":
    discard compareSquads(seasonFolder / "1998-05", Date(year: 1998, month: 5, day: 31))
  test "are those of the hosted game when a person leads a club":
    check compareSquads(mainMenu.makePath, beforeQualifiers) > 0
  test "are those of the hosted game when a person leads a country":
    check compareSquads(mainMenu.makePath, beforeQualifiers, leadCountry) > 0
