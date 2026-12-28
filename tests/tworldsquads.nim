## The national squads of a world, against those of the original.

import std/[options, os]
import countries, states, suites, world_days
import host/processor
import offices/[own_associations, own_people]
import original_saves/original_memory
import sim/games

const
  visitCountries = 0x4C400'u32
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  callUpPage = 0x4D038'u32
  daysToSee = 3
  playersToCallUp = 8

proc compareSquads(path: string; start: Date; prepare: proc (memory: OriginalMemory) = nil): int =
  ## Let some days bring nothing but national squads, from which some withdraw.
  let days = newWorldDays(path, prepare)
  let people = newPeople(days.world, days.display, {wrongDayForUnder21})
  var date = start
  result = 0
  for day in 1 .. daysToSee:
    days.vary(proc (memory: OriginalMemory) =
      if day > 1: memory.withdrawSome
      memory.goTo(date))
    result += days.compareStep("day " & $day, visitCountries, proc () =
      people.letCountriesNameSquads)
    date = date.dayAfter
  days.close

proc compareCallUps() =
  ## Let the person who leads England click through the pages of some players.
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    memory.leadCountry
    memory.goTo(beforeQualifiers))
  let people = newPeople(days.world, days.display)
  let members = days.world.game.listGoodOnes
  for number in 0 ..< playersToCallUp:
    let player = members[number]
    days.compareStep("player " & $number, callUpPage, seed = some(number), own = proc () =
      people.letPersonCallUp(player), registers = @[(eax, int(player))])
  days.close

suite "the national squads of a world":
  test "are those of the original when nobody plays":
    discard compareSquads(seasonFolder / "1998-05", Date(year: 1998, month: 5, day: 31))
  test "are those of the original when a person leads a club":
    check compareSquads(mainMenu.makePath, beforeQualifiers) > 0
  test "are those of the original when a person leads a country":
    check compareSquads(mainMenu.makePath, beforeQualifiers, leadCountry) > 0
  test "are those that a person calls up in the original":
    compareCallUps()
