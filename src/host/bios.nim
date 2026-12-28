## The BIOS services the program asks for: video, keyboard and printer.

import std/[options, strutils]
import ../original_saves/[guest_memory, layout]
import computer, graphics_card, input, mouse, processor

const
  vesaSuccess = 0x4F
  textMode = 0x5003
  noPrinter = 0x29 ## out of paper, and no answer in time
  paletteIndexPort = 0x3C8
  palettePort = 0x3C9
  statusPort = 0x3DA

proc serveVideo*(computer: Computer) =
  ## Answer interrupt 10h.
  template cpu: untyped = computer.processor
  case cpu[ah]
  of 0x00: discard # choose an old mode; the picture stays as it is
  of 0x0F: cpu[ax] = textMode
  of 0x4F:
    case cpu[al]
    of 0x02: discard # choose a mode; there is only one
    of 0x05: # show a bank, or say which it is
      if cpu[bh] == 0: computer.card.showBank(computer.memory, int(cpu[edx]))
    else: computer.miss("video service " & cpu[ax].toHex(4))
    cpu[ax] = vesaSuccess
  else: computer.miss("video service " & cpu[ax].toHex(4))

proc describeVideo*(computer: Computer; registers: Address): bool =
  ## Answer the questions about graphics modes, which the program asks in real mode with its
  ## registers in memory at `registers`. False if it is another question.
  let segment = computer.memory.read(registers + 0x22, uint16)
  let answer = 16 * segment.uint32 + computer.memory.read(registers, uint16)
  proc writeWords(address: Address; words: varargs[uint16]) =
    for i, word in words: computer.memory.write(address + 2 * uint32(i), word)
  case computer.memory.read(registers + 0x1C, uint16)
  of 0x4F00:
    computer.memory.writeBytes(answer, "VESA")
    writeWords(answer + 4, 0x102)
  of 0x4F01:
    # attributes, window, granularity 64, size 64, segment, -, function (2), row, size, format
    writeWords(answer, 0x1B, 7, 64, 64, uint16(videoWindow div 16), 0, 0, 0, pictureWidth,
               pictureWidth, pictureHeight, 0x1008, 0x0801, 1)
  else: return false
  computer.memory.write(registers + 0x1C, uint16(vesaSuccess))
  true

proc writePort*(computer: Computer; port: uint32; size: int; value: uint32) =
  ## The program sets colors through two ports.
  for i in 0 ..< size:
    let part = uint8((value shr (8 * i)) and 0xFF)
    case port + uint32(i)
    of paletteIndexPort: computer.card.choosePaletteEntry(part)
    of palettePort: computer.card.addPaletteLevel(part)
    else: discard

proc readPort*(computer: Computer; port: uint32): uint32 =
  ## What a port says.
  if port == statusPort: computer.card.readStatus else: 0

proc serveKeyboard*(computer: Computer) =
  ## Answer interrupt 16h.
  template cpu: untyped = computer.processor
  case cpu[ah]
  of 0x00, 0x10:
    let key = computer.input.takeKey
    if key.isSome: cpu[ax] = key.get
    else: computer.stop(failed, "the program waits for a key that nobody can press")
  of 0x01, 0x11:
    computer.ask
    let key = computer.input.nextKey
    cpu.setFlag(zero, key.isNone)
    if key.isSome: cpu[ax] = key.get
    computer.deliverMouse
  else: cpu[ax] = 0

proc servePrinter*(computer: Computer) =
  ## Answer interrupt 17h: there is no printer. The program looks for one at three places.
  computer.processor[ax] = noPrinter shl 8
