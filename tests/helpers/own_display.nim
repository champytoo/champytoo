## ChampyToo's display without a window, and a script of what the player does in front of it.

import std/[deques, options, times]
import pixel_canvas
import app/[exchange, photos, player_input, shown_game, window_display]
import io/game_files
import sim/random
import ui/[areas, controls, draw_commands, lettering, pictures]
from folders import gameFolder

# --- Scripts ---
# What a player does, as a script: moves of the mouse, keys and pauses. The time passes only when
# the game waits, so that nothing takes as long as it says.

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

# --- Own display ---
# ChampyToo's display without the original: a script does what the player does, and all that is
# painted goes to a canvas.

type Studio* = object
  files*: GameFiles
  script*: Script
  exchange: Exchange
  display*: WindowDisplay
  canvas*: PixelCanvas

const photoLuck = 1997'u32

proc newStudio*(game = ShownGame(); gameFolder = gameFolder): Studio =
  result = Studio(files: openGameFiles(gameFolder), script: newScript(), exchange: newExchange())
  let fonts = readGameFonts()
  result.canvas = newPixelCanvas(fonts)
  result.display = newWindowDisplay(result.exchange, result.script,
                                    newPhotos(result.files, Random(state: photoLuck)),
                                    fonts.measure, game)

proc paint*(studio: Studio): ref Picture =
  ## What the player sees now.
  for command in studio.exchange.takeDrawings: studio.canvas.carryOut(command)
  result = new Picture
  result[] = studio.canvas.pictures[shownScreen][]

proc controls*(studio: Studio): seq[Control] = studio.exchange.readControls

proc move*(script: Script; x, y: int; buttons: set[MouseButton] = {}; pause = DurationZero) =
  script.move(MouseState(x: x, y: y, buttons: buttons), pause)

proc click*(script: Script; area: Area; button = leftButton; pause = DurationZero) =
  ## Click in the middle.
  let (x, y) = (area.x + area.width div 2, area.y + area.height div 2)
  script.move(x, y, pause = pause)
  for buttons in [{button}, {}]: script.move(x, y, buttons)
