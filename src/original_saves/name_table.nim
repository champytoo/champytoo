## The original's table of names, sorted by their texts, and where it keeps it.

import addresses, original_memory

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

func placeOfName*(memory: OriginalMemory; number: int): Address =
  ## Where the record of a name is.
  let position = memory.read(namePositions + Address(4 * number), uint32)
  nameRecords + position * uint32(sizeof(NameRecord))

func readNameText*(memory: OriginalMemory; number: int): Address =
  ## Where the text of a name begins, for the record of somebody who gets it. The letter before it
  ## is only for the order of the names.
  memory.read(memory.placeOfName(number), Address) + 1
