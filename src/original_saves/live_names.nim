## The original's table of names, sorted by their texts, and where it keeps it.

import std/options
import ../sim/[games, new_names]
import guest_memory, layout

type NameRecord* {.packed.} = object
  text*: Address
  kind*: uint8
  link*: int16 ## the club or person it belongs to
  number*: uint32
  count*: uint16

const
  nameRecords* = 0x8F06D8'u32.listed ## the table
  namePositions* = 0x8C18D8'u32.listed ## and for each name's number, its position there
  nameCount* = 0xA06068'u32.listed
  mostNames* = 45000 ## that there is room for
  (firstNameKind, familyNameKind) = (3'u8, 4'u8)

func toKind(number: uint8): NameKind =
  case number
  of firstNameKind: firstName
  of familyNameKind: familyName
  else: otherName

func readNames*(memory: GuestMemory): seq[KnownName] =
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

func readNameText*(memory: GuestMemory; number: int): Address =
  ## Where the text of a name begins, for the record of somebody who gets it. The letter before it
  ## is only for the order of the names.
  let position = memory.read(namePositions + Address(4 * number), uint32)
  memory.read(nameRecords + position * uint32(sizeof(NameRecord)), Address) + 1
