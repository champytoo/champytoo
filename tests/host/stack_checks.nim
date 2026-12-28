## Leave out the check of the stack that begins many of the original's routines.
##
## The compiler put it there, to end the program with a message if it ran out of stack. It is about
## a tenth of the work on an ordinary day.

import original_saves/original_memory
import executable, layout

const
  checkStack = 0xBE238'u32.listed
  pushNumber = 0x68'u8 ## `push` with the size the routine needs, and then `call`
  call = 0xE8'u8
  callAt = 5'u32
  size = 10'u32 ## of the two instructions
  doNothing = "\x66\x2E\x0F\x1F\x84\0\0\0\0\0" ## one instruction of the same size

func checksStack(memory: OriginalMemory; address: Address): bool =
  ## Does the program push a number and call the check here?
  memory.read(address, uint8) == pushNumber and
    memory.read(address + callAt, uint8) == call and
    address + size + memory.read(address + callAt + 1, uint32) == checkStack

func removeStackChecks*(memory: OriginalMemory; program: Program) =
  ## Take every check out of the program's code. Do so before it runs.
  for address in program.base ..< program.codeEnd - size:
    if memory.checksStack(address): memory.writeBytes(address, doNothing)
