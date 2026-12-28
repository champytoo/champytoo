## How far the match of today is, for a game that is closed during it.
##
## The port holds a match in one piece, so a game that goes on would have to begin it again from the
## first fan. This note in the saved memory says where to go on instead. It lies below what the
## program has on its stack, where nothing else is.

import std/options
import mode/match_day
import original_saves/[addresses, original_memory]
import computer, processor, stand_ins

type Interruption* = object
  step*: DayPart
  before*: string ## what the match has to bring back into the memory when it is over

const
  mark = "a match goes on"

func start(registers: Registers; size: int): Address = registers[esp] - uint32(size)

func isInside*(computer: Computer; registers: Registers): bool =
  ## Is the match held during other work of the port, which will begin again itself?
  computer.restart.isNone or computer.restart.get.registers[esp] != registers[esp]

proc note*(computer: Computer; registers: Registers; interruption: Interruption) =
  ## Let a game that is saved from now on go on as the memory is now, with this step.
  let text = interruption.before & char(ord(interruption.step)) & mark
  computer.restart.get.memory = @[(registers.start(text.len), text)]

proc findInterruption*(computer: Computer; registers: Registers; size: int): Option[Interruption] =
  ## The note in a game that goes on, with so many bytes to bring back. It is needed only once.
  let memory = computer.memory
  let start = registers.start(size + 1 + mark.len)
  let text = memory.readBytes(start, size + 1 + mark.len)
  if text[size + 1 .. ^1] != mark: return
  memory.writeBytes(start, newString(text.len))
  some(Interruption(step: DayPart(text[size]), before: text[0 ..< size]))
