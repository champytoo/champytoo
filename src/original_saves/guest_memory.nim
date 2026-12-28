## The block of memory the original runs in. An address is an offset into it.

import std/options
import ../io/bytes
import layout

type
  GuestMemoryBlock = object
    allocation: pointer
    start: ptr UncheckedArray[byte]
    heapTop*: Address ## where the part begins that nobody has asked for yet
  GuestMemory* = ref GuestMemoryBlock

const alignment = 0x4000'u ## the largest page of the computers this runs on

proc `=destroy`(memory: GuestMemoryBlock) =
  if memory.allocation != nil: deallocShared(memory.allocation)

proc newGuestMemory*(): GuestMemory =
  ## Empty memory.
  result = GuestMemory(heapTop: heapStart)
  result.allocation = allocShared0(memorySize.uint + alignment)
  let address = cast[uint](result.allocation)
  result.start = cast[ptr UncheckedArray[byte]]((address + alignment - 1) and not (alignment - 1))

func place*(memory: GuestMemory; address: Address; size: Natural): pointer =
  ## Where `size` bytes at `address` really are.
  if address.int + size > memorySize.int:
    raise newException(IndexDefect, "address " & $address & " is outside of the memory")
  addr memory.start[address]

func view*(memory: GuestMemory; address: Address; count: Natural;
           T: typedesc): ptr UncheckedArray[T] =
  ## The `count` records of type `T` at `address`, for work that goes through many of them.
  cast[ptr UncheckedArray[T]](memory.place(address, count * sizeof(T)))

func read*(memory: GuestMemory; address: Address; T: typedesc[Number]): T =
  ## The number of type `T` at `address`.
  result = default(T)
  copyMem(addr result, memory.place(address, sizeof(T)), sizeof(T))

func write*(memory: GuestMemory; address: Address; value: Number) =
  ## Store a number, as wide as its type.
  copyMem(memory.place(address, sizeof(value)), addr value, sizeof(value))

func readBytes*(memory: GuestMemory; address: Address; size: Natural): string =
  ## The `size` bytes at `address`.
  result = newString(size)
  if size > 0: copyMem(addr result[0], memory.place(address, size), size)

func writeBytes*(memory: GuestMemory; address: Address; data: string) =
  ## Copy `data` to `address`.
  if data.len > 0: copyMem(memory.place(address, data.len), addr data[0], data.len)

func readText*(memory: GuestMemory; address: Address): string =
  ## The zero-terminated text at `address`.
  var next = address
  result = ""
  while (let character = memory.read(next, uint8); character != 0):
    result.add char(character)
    inc next

func allocate*(memory: GuestMemory; size: uint32): Option[Address] =
  ## The address of `size` new bytes, or none when the memory is full.
  let address = memory.heapTop
  if size > memorySize - address: return none(Address)
  memory.heapTop = (address + size + pageSize - 1) div pageSize * pageSize
  some address
