## New players who are not in the database, against the original's.

import std/[options, strutils]
import host/[computer, processor]
import original_saves/[game_reader, original_memory]
import sim/games
import pairs, states, suites

const
  listNamesAt = 0x66AB4'u32
  listAt = 0x4F00000'u32 ## where the original has nothing
  countAt = 0x4F10000'u32
  countryStep = 3

proc listNames(computer: Computer): seq[Note] =
  ## The names of both kinds that every third country has for new players.
  let memory = computer.memory
  result = @[]
  for id, country in memory.readGame.clubs:
    if country.continent.isNone or int(id) mod countryStep != 0: continue
    for kind in 1 .. 2:
      let start = int(id) - 100 # it can be negative
      computer.call(listNamesAt, {eax: start, edx: int(id), ebx: kind, ecx: int(listAt)},
                    int(countAt))
      let count = int(memory.read(countAt, uint32))
      result.add Note(what: "names of kind $1 from $2".format(kind, id),
                      result: memory.readBytes(listAt, 4 * count))

suite "new players":
  test "have names of their country":
    let pair = newPair(mainMenu)
    pair.doBoth(listNames)
    pair.compareEverything
