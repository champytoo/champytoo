## Where things are in the memory the original runs in.
##
## The original is linked across video memory and cannot run where it is linked: it runs `slide`
## above its listing addresses, the ones Ghidra shows.

type
  Address* = uint32
  PageCounts* = array[4, uint8]
    ## How many pages of each kind are open, one on top of the other.
  MemoryPlace* = tuple[address: Address, size: int] ## where something is kept
  Segment* = object
    ## One of the segments the program runs with, as DOS/4GW sets them up.
    selector*: uint16
    base*: Address

const
  slide = 0x1000000'u32
  heapStart* = 0x2000000'u32
  memorySize* = 0x5000000'u32
  pageSize* = 0x1000'u32

  # The first megabyte: BIOS data, DOS memory and the window to the graphics card.
  lowSize* = 0x110000'u32
  tickCounter* = 0x46C'u32      ## the BIOS clock
  routineReturned* = 0x500'u32  ## a called routine returns here
  mouseReturned* = 0x510'u32    ## the program's mouse handler returns here
  textPlace* = 0x700'u32        ## a text for the program to draw
  messagePlace* = 0x900'u32     ## the title and the words of a message
  descriptorTable* = 0x800'u32
  pausePlace* = 0x2000'u32      ## where a day goes on after a page about a player, up to 0x2810
  jobPausePlace* = 0x2900'u32   ## where a day goes on after a page about a manager's job
  dosMemoryStart* = 0x20000'u32
  videoWindow* = 0xA0000'u32    ## one bank of the picture

  codeSegment* = Segment(selector: 0x08, base: 0)
  dataSegment* = Segment(selector: 0x10, base: 0)
  prefixSegment* = Segment(selector: 0x18, base: 0x1000)       ## DOS's program segment prefix
  environmentSegment* = Segment(selector: 0x20, base: 0x1200)

func listed*(address: Address): Address =
  ## Where the program really has what the listing shows at `address`.
  address + slide

func toListed*(address: Address): Address =
  ## The listing address of a place in memory, for messages.
  address - slide
