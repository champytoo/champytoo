## The memory services of the DOS extender, interrupt 31h (DPMI).

import std/[options, strutils]
import ../original_saves/[guest_memory, layout]
import bios, computer, processor

const unknown = 0xFFFFFFFF'u32

template cpu(computer: Computer): untyped = computer.processor

proc readSegmentBase(computer: Computer) =
  ## Where the segment in `bx` starts.
  var base = 0'u32
  for segment in [prefixSegment, environmentSegment]:
    if segment.selector == computer.cpu[bx]: base = segment.base
  computer.cpu[cx] = base shr 16
  computer.cpu[dx] = base and 0xFFFF

proc allocateLow(computer: Computer) =
  ## Memory in the first megabyte.
  let address = computer.dosMemoryTop
  computer.dosMemoryTop += 16 * computer.cpu[bx]
  computer.cpu[ax] = address div 16
  computer.cpu[dx] = dataSegment.selector

proc callRealMode(computer: Computer) =
  ## An interrupt in real mode. The program only asks the video BIOS about its modes.
  let interrupt = computer.cpu[bl]
  if interrupt != 0x10 or not computer.describeVideo(computer.cpu[edi]):
    computer.miss("real mode interrupt " & interrupt.toHex(2))

proc readVersion(computer: Computer) =
  ## DPMI 0.90 on a 486.
  computer.cpu[ax] = 0x5A
  computer.cpu[bx] = 1
  computer.cpu[ecx] = 4

proc readFreeMemory(computer: Computer) =
  ## How much memory is left, in bytes and in pages; the rest is unknown.
  let answer = computer.cpu[edi]
  let free = memorySize - computer.memory.heapTop
  for i in 0'u32 .. 11:
    computer.memory.write(answer + 4 * i, if i == 0: free elif i <= 6: free div pageSize
                                          else: unknown)

proc allocateHigh(computer: Computer) =
  ## Memory above the first megabyte.
  let address = computer.memory.allocate((computer.cpu[bx] shl 16) or computer.cpu[cx])
  if address.isNone:
    computer.cpu.setFlag(carry, true)
    return
  let upper = address.get shr 16
  let lower = address.get and 0xFFFF
  computer.cpu[bx] = upper
  computer.cpu[cx] = lower
  computer.cpu[si] = upper # its handle, for giving it back
  computer.cpu[di] = lower

proc serveExtender*(computer: Computer) =
  ## Answer interrupt 31h.
  computer.cpu.setFlag(carry, false)
  case computer.cpu[ax]
  of 0x0006: computer.readSegmentBase
  of 0x0100: computer.allocateLow
  of 0x0300: computer.callRealMode
  of 0x0400: computer.readVersion
  of 0x0500: computer.readFreeMemory
  of 0x0501: computer.allocateHigh
  of 0x0101, 0x0502, 0x0600, 0x0601: discard # freeing and locking memory
  else:
    computer.miss("extender service " & computer.cpu[ax].toHex(4))
    computer.cpu.setFlag(carry, true)
