## The driver of the mouse. The program installs a handler, and is interrupted for each event.

import std/[options, strutils]
import ../original_saves/[guest_memory, layout]
import computer, input, processor

const scale = 4 ## the program asks for a range of 2560 and divides by four

func toBits(buttons: set[MouseButton]): uint32 = cast[uint8](buttons)
func toBits(changes: set[MouseChange]): uint32 = cast[uint8](changes)
func toChanges(bits: uint32): set[MouseChange] = cast[set[MouseChange]](uint8(bits and 0x1F))

proc callHandler(computer: Computer; handler: MouseHandler; changes: set[MouseChange]) =
  ## Run the program's handler now; `finishMouse` later puts everything back.
  template cpu: untyped = computer.processor
  let mouse = computer.input.mouse
  let stack = cpu[esp] - 8
  computer.input.interrupted = some(cpu.readRegisters)
  computer.memory.write(stack, mouseReturned)
  computer.memory.write(stack + 4, uint32(codeSegment.selector))
  cpu[esp] = stack
  cpu[eax] = changes.toBits
  cpu[ebx] = mouse.buttons.toBits
  cpu[ecx] = uint32(mouse.x * scale)
  cpu[edx] = uint32(mouse.y)
  cpu[esi] = 0
  cpu[edi] = 0
  cpu[eip] = handler.address

proc deliverMouse*(computer: Computer) =
  ## Hand the oldest waiting mouse event to the program, if it can take one now.
  let changes = computer.input.takeMouse
  if computer.input.handler.isNone: return
  let handler = computer.input.handler.get
  if changes * handler.wanted != {}: computer.callHandler(handler, changes * handler.wanted)

proc finishMouse*(computer: Computer) =
  ## The program's handler returned: go on with what it interrupted.
  computer.processor.writeRegisters(computer.input.interrupted.get)
  computer.input.interrupted = none(Registers)

proc serveMouse*(computer: Computer) =
  ## Answer interrupt 33h.
  template cpu: untyped = computer.processor
  template mouse: untyped = computer.input.mouse
  case cpu[ax]
  of 0x0: # is there a mouse?
    cpu[ax] = 0xFFFF
    cpu[bx] = 2
  of 0x3: # where is it?
    computer.ask
    cpu[bx] = mouse.buttons.toBits
    cpu[cx] = uint32(mouse.x)
    cpu[dx] = uint32(mouse.y)
  of 0x4: # put it somewhere
    mouse.x = int(cpu[cx])
    mouse.y = int(cpu[dx])
  of 0x7, 0x8, 0xF: discard # ranges and speed: the window has its own
  of 0xC: computer.input.handler = some(MouseHandler(address: cpu[edx], wanted: cpu[cx].toChanges))
  else: computer.miss("mouse service " & cpu[ax].toHex(4))
