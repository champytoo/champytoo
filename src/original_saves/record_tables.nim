## Where the original keeps its lists of records.

import ../io/[records, texts]
import addresses, original_memory

type
  RecordTable* = object
    ## Where the original keeps all records of a kind.
    start*: Address
    size*: int ## of a record
    count*: Address ## where the number of records is

const
  clubTable* = RecordTable(start: 0x585260, size: 0x5BA, count: 0xA3AF6A)
  managerTable* = RecordTable(start: 0x1EFDB0, size: 0x27, count: 0xA3AF30)
  humanTable* = RecordTable(start: 0x18BBC8, size: 0x11FB, count: 0xA4495A)
  playerTable* = RecordTable(start: 0x1F3DE0, size: 0x168, count: 0xA3AF32)
  competitionTable* = RecordTable(start: 0x172D08, size: 0x7D4, count: 0xA3AF2C)
  transferTable* = RecordTable(start: 0xF9850, size: 0x15, count: 0xA3AF26)

func placeOf*(table: RecordTable; number: int): tuple[address: Address; size: int] =
  (table.start.listed + Address(number * table.size), table.size)

func open*(memory: OriginalMemory; table: RecordTable; number: int; isWriting: bool): Record =
  ## A record of a table.
  let (start, size) = table.placeOf(number)
  openRecord(memory.place(start, size), size, isWriting)

func text*(memory: OriginalMemory; table: RecordTable; number: int; offset: Address): string =
  ## The text whose address is in a record.
  let start = table.start.listed + Address(number * table.size)
  memory.readText(memory.read(start + offset, Address)).decode

func count*(memory: OriginalMemory; table: RecordTable): int =
  ## How many records a table has.
  if table == humanTable: int(memory.read(table.count.listed, uint8))
  else: int(memory.read(table.count.listed, int16))
