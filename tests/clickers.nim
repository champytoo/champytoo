## Somebody at the window who clicks targets by their numbers, wherever they are on the page, and
## remembers what every page said.

import std/[deques, options, sequtils, times]
import app/[exchange, player_input]
import ui/[controls, draw_commands, mouse]

type Clicker* = ref object of InputSource
  exchange*: Exchange
  numbers*: Deque[int] ## still to be clicked
  inputs: Deque[PlayerInput]
  texts*: seq[seq[string]] ## of each page on which something was clicked
  now: Duration
  glances: int ## that the game has taken since the last click

const
  moment = initDuration(milliseconds = 10)
  mostGlances = 20 ## before the next click, on a page that does not stop to wait for it

func newClicker*(exchange: Exchange): Clicker = Clicker(exchange: exchange)

proc noteTexts*(clicker: Clicker) =
  ## Remember what was written since the last time.
  let commands = clicker.exchange.takeDrawings
  clicker.texts.add commands.filterIt(it.kind == textCommand).mapIt(it.text)

proc click(clicker: Clicker; number: int) =
  let found = clicker.exchange.readControls.filterIt(it.number == number)
  doAssert found.len > 0, "nothing with the number " & $number & " on " & $clicker.texts[^1]
  let (x, y) = found[0].middle
  for buttons in [{}, {leftButton}, {}]:
    clicker.inputs.addLast PlayerInput(kind: mouseInput,
                                       mouse: MouseState(x: x, y: y, buttons: buttons))

method time(clicker: Clicker): Duration = clicker.now

method next(clicker: Clicker; patience: Option[Duration]): Option[PlayerInput] =
  clicker.now += moment
  if clicker.inputs.len == 0:
    inc clicker.glances
    if patience.isSome and clicker.glances <= mostGlances: return none(PlayerInput)
    clicker.glances = 0
    doAssert clicker.numbers.len > 0, "the game waits, but nothing is left to click"
    clicker.noteTexts
    clicker.click(clicker.numbers.popFirst)
  some(clicker.inputs.popFirst)
