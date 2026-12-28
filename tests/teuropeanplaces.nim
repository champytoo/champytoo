## Who gets how many places in the UEFA Cup, against the original's rules.

import std/[options, os]
import host/[computer, european_places_bridge]
import original_saves/[addresses, european_points_reader, game_reader, original_memory]
import sim/european_places
import pairs, player, states, suites

const
  yearAt = 0xA4496F'u32.listed
  randomAt = 0xF6ED8'u32.listed
  playedAt = 0xA448FB'u32.listed ## for each country, one byte
  countryCount = 9
  regionAt = 0x1E'u32 ## in a country

proc moveCountries(memory: OriginalMemory) =
  ## Put most of Europe where hardly anybody wins the award, so that the last countries get it.
  const seldom = [9'i16, 18, 19, 19, 18]
  var count = 0
  for country in memory.readCountries(memory.readGame):
    memory.write(country.country.placeOf.address + regionAt, seldom[count mod seldom.len])
    inc count

proc sharePlaces(year: int; seed: uint32; everybodyPlays: bool;
                 isSeldom = false): int =
  ## Share the places in both, for a season that begins in a year. Returns how many messages came.
  let where = $year & " with " & $seed
  var pair = newPair(seasonFolder / "1998-07", proc (memory: OriginalMemory) =
    memory.write(yearAt, uint8(year - 1900))
    memory.write(randomAt, seed)
    if isSeldom: memory.moveCountries
    if everybodyPlays:
      for country in 0'u32 ..< countryCount: memory.write(playedAt + country, 1'u8))
  pair.ignoresAnswers = true
  var answer = pair.begin(sharePlacesAt, noRegisters, where)
  result = 0
  while answer.isNone:
    inc result
    answer = pair.press(doneControl, where & ", message " & $result)
  pair.compareEverything

suite "the places in the UEFA Cup":
  test "go to the best countries and to the fairest ones":
    check sharePlaces(1997, 1, everybodyPlays = false) == 1
    check sharePlaces(1998, 1, everybodyPlays = false) == 1
    check sharePlaces(1996, 1, everybodyPlays = true) == 0
    var messages: set[0 .. 9]
    for seed in 1'u32 .. 6:
      messages.incl sharePlaces(1998 + int(seed), 7919 * seed, everybodyPlays = true,
                                isSeldom = seed mod 2 == 0)
    check messages.len > 1
