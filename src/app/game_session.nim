## A game that runs beside the window, as the window sees it.
##
## There are two kinds: the original (`session.nim`), and the port's own (`port_session.nim`).

import std/[options, times]
import ../ui/[controls, draw_commands, ending, mouse, typing]
import player_input
export ending

type GameSession* = ref object of RootObj

method send*(session: GameSession; input: PlayerInput) {.base.} = discard
  ## The player has done something. When they leave, the game ends as soon as it waits for them.

method takeDrawings*(session: GameSession): seq[DrawCommand] {.base.} = discard
  ## What was drawn since the last time, up to a whole picture.

method controls*(session: GameSession): seq[Control] {.base.} = discard
  ## What can be clicked now.

method typing*(session: GameSession): Typing {.base.} = discard
  ## Is the player typing a text, and what was the last letter?

method silence*(session: GameSession): Duration {.base.} = discard
  ## For how long the game has been computing without waiting for the player.

method nextEvent*(session: GameSession): Option[string] {.base.} = discard
  ## The next notable thing that happened, for a log.

method ending*(session: GameSession): Option[Ending] {.base.} = discard
  ## Why the game has ended, if it has.

proc sendMouse*(session: GameSession; mouse: MouseState) =
  ## The mouse is somewhere else, or its buttons are.
  session.send(PlayerInput(kind: mouseInput, mouse: mouse))

proc sendKey*(session: GameSession; code: uint16) =
  ## A key was pressed: its code in `keyboard.nim`.
  session.send(PlayerInput(kind: keyInput, code: code))

proc leave*(session: GameSession) = session.send(PlayerInput(kind: leaveInput))
  ## Let the game be kept and end, as soon as it waits for the player.
