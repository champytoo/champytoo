## A date as most of the original's routines take it: the day, the month and the year in registers.

import ../original_saves/guest_memory
import ../sim/calendar
import processor, stand_ins

const firstYear = 1900

func readDate*(registers: Registers): Date =
  ## From `eax`, `edx` and `ebx`.
  Date(day: int(registers[eax] and 0xFF), month: int(registers[edx] and 0xFF),
       year: firstYear + int(registers[ebx] and 0xFF))

func readArgument*(memory: GuestMemory; registers: Registers; number: int): int =
  ## A small number on the stack, from 1 on.
  int(memory.read(registers[esp] + uint32(4 * number), int16))
