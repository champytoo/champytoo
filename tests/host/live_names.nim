## All names of the running original, as the rules for new people see them.

import std/options
import original_saves/[name_table, original_memory]
import sim/games
import sim/players/new_names
export name_table

const
  (firstNameKind, familyNameKind) = (3'u8, 4'u8)

func toKind(number: uint8): NameKind =
  case number
  of firstNameKind: firstName
  of familyNameKind: familyName
  else: otherName

func readNames*(memory: OriginalMemory): seq[KnownName] =
  ## All names, in the order of their numbers.
  let count = int(memory.read(nameCount, uint32))
  let table = memory.view(nameRecords, count, NameRecord)
  let positions = memory.view(namePositions, count, uint32)
  result = newSeq[KnownName](count)
  for number, name in result.mpairs:
    let position = int(positions[number])
    if position >= count: raise newException(IndexDefect, "no name at " & $position)
    name.kind = table[position].kind.toKind
    name.people = int(cast[int16](table[position].count))
    if table[position].link >= 0: name.nation = some(ClubId(table[position].link))
