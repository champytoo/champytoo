## How somebody who comes into the game gets a name of his country.

import original_saves/[addresses, original_memory, random_reader]
import sim/[market, new_names, new_players]
import computer, live_game, live_names, live_people, new_names_bridge

type NameTable* = object
  ## All names, and where in the world each country is. To read them takes a while.
  names: seq[KnownName]
  homes: seq[Home]

func readNameTable*(memory: OriginalMemory): NameTable =
  NameTable(names: memory.readNames, homes: memory.readHomes)

proc giveName*(people: LivePeople; table: NameTable; nation: ClubId; record: Address) =
  ## Draw a first and a family name, and put them at the start of the record of a person.
  let memory = people.memory
  proc list(kind: NameKind): seq[int] =
    result = listSomeNames(table.names, table.homes, nation, people.market.club(nation).whim, kind,
                           people.random)
    people.storeRandom
    people.computer.restartRandom
    people.random = memory.readRandom
  let first = list(firstName)
  let choice = NameChoice(first: first, family: list(familyName))
  let names = choice.drawNames(table.names, proc (place: int): string =
    memory.readText(memory.readNameText(place)), people.random)
  for i, place in [names.first, names.family]:
    memory.write(record + Address(4 * i), memory.readNameText(place))
