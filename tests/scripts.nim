## What a player does, as a script: moves of the mouse, keys and pauses. The time passes only when
## the game waits, so that nothing takes as long as it says.

import std/[deques, options, times]
import app/[keyboard, player_input]
import ui/mouse

type
  Script* = ref object of InputSource
    now: Duration
    steps: Deque[Step]
  Step = object
    pause: Duration ## before it
    input: PlayerInput
  ScriptOver* = object of CatchableError
    ## Raised when the game still waits and nothing is left to do.

func newScript*(): Script = Script()

func add*(script: Script; input: PlayerInput; pause = DurationZero) =
  ## Do something after a pause.
  script.steps.addLast Step(pause: pause, input: input)

func move*(script: Script; mouse: MouseState; pause = DurationZero) =
  script.add(PlayerInput(kind: mouseInput, mouse: mouse), pause)

func press*(script: Script; key: KeyCode; pause = DurationZero) =
  script.add(PlayerInput(kind: keyInput, code: key), pause)

func isOver*(script: Script): bool = script.steps.len == 0

method time*(script: Script): Duration = script.now

method letPass*(script: Script; time: Duration) = script.now += time

method next*(script: Script; patience: Option[Duration]): Option[PlayerInput] =
  if script.steps.len > 0 and (patience.isNone or script.steps[0].pause <= patience.get):
    let step = script.steps.popFirst
    script.now += step.pause
    return some(step.input)
  if patience.isNone: raise newException(ScriptOver, "the game waits, but the script is over")
  if script.steps.len > 0: script.steps[0].pause -= patience.get
  script.now += patience.get
  none(PlayerInput)
