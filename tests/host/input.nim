## The keyboard and the mouse as the program sees them, which is only when it asks for them.

import std/[deques, options]
import app/player_input
import original_saves/original_memory
import ui/controls
import processor

export controls

type
  MouseChange* = enum
    ## What the driver of the mouse can report, in the order of its bits.
    moved, leftDown, leftUp, rightDown, rightUp
  MouseHandler* = object
    ## The program's own routine for the mouse, and what it wants to hear of.
    address*: Address
    wanted*: set[MouseChange]
  Input* = object
    keys: Deque[uint16] ## BIOS codes: scan code above, character below
    mouse*: MouseState ## as the program knows it
    mouseEvents: Deque[MouseState]
    lookouts: int ## requests for input since a button last changed
    handler*: Option[MouseHandler]
    interrupted*: Option[Registers] ## where the program was when its mouse handler was called

const lookoutsBetweenButtons = 3 ## the program must see a press before its release

const biosCodes: array[SpecialKey, uint16] = [
  0x001B, # which no real key has: the original takes it for Escape
  0x011B, 0x0E08, 0x1C0D]

func toBios*(key: SpecialKey): uint16 = biosCodes[key]

func toBios*(code: KeyCode): uint16 =
  for key, bios in biosCodes:
    if code == key.code: return bios
  uint16(code.character)

func toKeyCode*(bios: uint16): KeyCode =
  ## The key that has this code.
  for key, code in biosCodes:
    if code == bios: return key.code
  char(bios).code

func newInput*(): Input =
  ## No keys waiting, the mouse in the middle.
  Input(mouse: restingMouse(), lookouts: lookoutsBetweenButtons)

func pressKey*(input: var Input; code: uint16) =
  ## Add a key.
  input.keys.addLast code

func nextKey*(input: Input): Option[uint16] =
  ## The key that the program gets next, if one was pressed.
  if input.keys.len > 0: some(input.keys.peekFirst) else: none(uint16)

func takeKey*(input: var Input): Option[uint16] =
  ## The next key, which the program has then taken.
  result = input.nextKey
  if result.isSome: input.keys.popFirst

func takeCharacter*(input: var Input): Option[uint8] =
  ## The next key's character. A key without one gives 0 and then its scan code.
  let key = input.takeKey
  if key.isNone: return none(uint8)
  result = some(uint8(key.get and 0xFF))
  if result.get == 0: input.keys.addFirst key.get shr 8

func moveMouse*(input: var Input; state: MouseState) =
  ## The mouse is somewhere else now, or its buttons are. The program only gets the last of several
  ## moves.
  if input.mouseEvents.len > 0 and input.mouseEvents.peekLast.buttons == state.buttons:
    input.mouseEvents.popLast
  input.mouseEvents.addLast state

func mouseWaiting*(input: Input): bool =
  ## Is there a move or a button that the program has not heard of?
  input.mouseEvents.len > 0

func noteRequest*(input: var Input) =
  ## The program asks for input.
  inc input.lookouts

func describeChange(before, after: MouseState): set[MouseChange] =
  result = {moved}
  if leftButton in after.buttons - before.buttons: result.incl leftDown
  if leftButton in before.buttons - after.buttons: result.incl leftUp
  if rightButton in after.buttons - before.buttons: result.incl rightDown
  if rightButton in before.buttons - after.buttons: result.incl rightUp

func takeMouse*(input: var Input): set[MouseChange] =
  ## Let the program know of the next move or button, and return what changed: nothing if there is
  ## none, or if it is still busy with the last.
  if not input.mouseWaiting or input.interrupted.isSome: return {}
  let next = input.mouseEvents.peekFirst
  if next.buttons != input.mouse.buttons:
    if input.lookouts < lookoutsBetweenButtons: return {}
    input.lookouts = 0
  result = describeChange(input.mouse, next)
  input.mouse = next
  input.mouseEvents.popFirst
