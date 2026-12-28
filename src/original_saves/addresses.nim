## Where things are in the memory the original runs in.
##
## The original is linked across video memory and cannot run where it is linked: it runs `slide`
## above its listing addresses, the ones Ghidra shows.

type
  Address* = uint32
  MemoryPlace* = tuple[address: Address, size: int] ## where something is kept

const
  slide = 0x1000000'u32
  heapStart* = 0x2000000'u32
  memorySize* = 0x5000000'u32
  pageSize* = 0x1000'u32

func listed*(address: Address): Address =
  ## Where the program really has what the listing shows at `address`.
  address + slide
