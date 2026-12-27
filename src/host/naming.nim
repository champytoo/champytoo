## How somebody who comes into the game gets a name of his country.

import ../sim/[market, new_names, new_players, random]
import computer, guest_memory, layout, live_game, live_names, live_people, live_random,
    new_names_bridge

type NameTable* = object
  ## All names, and where in the world each country is. To read them takes a while.
  names: seq[KnownName]
  homes: seq[Home]

func readNameTable*(memory: GuestMemory): NameTable =
  NameTable(names: memory.readNames, homes: memory.readHomes)

proc giveName*(people: LivePeople; table: NameTable; nation: ClubId; record: Address) =
  ## Draw a first and a family name, and put them at the start of the record of a person.
  const starts = 100
  let memory = people.memory
  proc list(kind: NameKind): seq[int] =
    let start = people.random.below(starts)
    var random = beginNames(start, kind, people.market.club(nation).whim)
    result = listNames(table.names, table.homes, nation, kind, random)
    people.computer.restartRandom
    people.random = memory.readRandom
  let first = list(firstName)
  let choice = NameChoice(first: first, family: list(familyName))
  let names = choice.drawNames(table.names, proc (place: int): string =
    memory.readText(memory.readNameText(place)), people.random)
  for i, place in [names.first, names.family]:
    memory.write(record + Address(4 * i), memory.readNameText(place))
