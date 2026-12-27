## What can be clicked on the original's current screen.
##
## Every screen fills in one table of areas, and one routine compares the mouse with it.

import guest_memory, layout

type Control* = object
  number*: int ## the value the original gives a click there
  x*, y*, width*, height*: int

const
  table = 0xA0606C'u32.listed
  size = 22'u32
  count = 150
  activeAt = 10'u32

func readField(memory: GuestMemory; number: int; offset: uint32): int =
  int(memory.read(table + uint32(number) * size + offset, int16))

func readControl*(memory: GuestMemory; number: int): Control =
  ## A control, whether it is in force or not.
  Control(number: number, x: memory.readField(number, 0), y: memory.readField(number, 2),
          width: memory.readField(number, 4), height: memory.readField(number, 6))

func isActive(memory: GuestMemory; number: int): bool =
  memory.readField(number, activeAt) != 0

func readControls*(memory: GuestMemory): seq[Control] =
  ## The areas in force.
  for number in 0 ..< count:
    if memory.isActive(number): result.add memory.readControl(number)

func middle*(control: Control): tuple[x, y: int] =
  ## The middle of a control.
  (control.x + control.width div 2, control.y + control.height div 2)
