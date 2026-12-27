## What can be clicked on the original's current screen.
##
## Every screen fills in one table of areas, and one routine compares the mouse with it.

import std/options
import ../ui/page
import guest_memory, layout
from computer import PageCounts

type Control* = object
  number*: int ## the value the original gives a click there
  x*, y*, width*, height*: int

const
  table = 0xA0606C'u32.listed
  size = 22'u32
  count = 150
  activeAt = 10'u32
  draggableAt = 18'u32
  opensPlayers* = 0xA3AF82'u32.listed ## whether this page has controls that open a player's page
  opensManagers = 0xA3AF84'u32.listed
  opensClubs* = 0xA3AF86'u32.listed
  pageCountsAt = [0xA4495E'u32, 0xA44962, 0xA44963, 0xA44964] ## competition, manager, player, club
  none = -1
  glassColor = -2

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

func isDraggable*(memory: GuestMemory; number: int): bool =
  ## Is it a control that is dragged rather than clicked?
  memory.readField(number, draggableAt) != 0

func indexOf[Id](id: Option[Id]): int = (if id.isSome: int(id.get) else: none)

proc addControl*(memory: GuestMemory; target: Target) =
  ## Let an area of a page of the port be clicked.
  let color = if target.box.isNone: none
              elif target.box.get.isGlass: glassColor
              else: target.box.get.color
  let start = table + uint32(target.number) * size
  for i, value in [target.area.x, target.area.y, target.area.width, target.area.height, color,
                   ord(not target.isResting), indexOf(target.club), indexOf(target.player),
                   indexOf(target.manager),
                   ord(target.isDraggable), ord(target.isHint)]:
    memory.write(start + uint32(2 * i), int16(value))
  if target.player.isSome: memory.write(opensPlayers, 1'i16)
  if target.manager.isSome: memory.write(opensManagers, 1'i16)
  if target.club.isSome: memory.write(opensClubs, 1'i16)

func readPageCounts*(memory: GuestMemory): PageCounts =
  ## How many pages of each kind are open. The original limits that.
  for i, count in result.mpairs: count = memory.read(pageCountsAt[i].listed, uint8)

proc writePageCounts*(memory: GuestMemory; counts: PageCounts) =
  for i, count in counts: memory.write(pageCountsAt[i].listed, count)
