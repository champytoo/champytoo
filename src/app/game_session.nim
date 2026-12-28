## The game, beside the window. It has a thread of its own, and all that this shares with the window
## is in `exchange.nim`.

import std/[options, times]
import ../io/game_files
import ../sim/random
import ../ui/[controls, display, draw_commands, ending, folder_answer, game_fonts, mouse, typing]
import exchange, photos, player_input, window_display
export ending

type
  Game* = proc (display: WindowDisplay) {.gcsafe.}
    ## All of a game, from the front menu until the player quits. `PlayerLeft` goes through it when
    ## they close the window: whoever keeps the game then has to raise it again.
  GameSession* = ref object
    exchange: Exchange
    files: GameFiles
    luck: Random
    source: InputSource
    game: Game
    endings: Channel[Ending]
    ended: Option[Ending]
    thread: Thread[GameSession]

proc play(session: GameSession) {.thread.} =
  ## The game's thread. Whatever happens in it, the window hears of the end.
  let display = newWindowDisplay(session.exchange, session.source,
                                 newPhotos(session.files, session.luck),
                                 session.files.readGameFonts.measure)
  let ending =
    try:
      session.game(display)
      Ending(reason: exited)
    except PlayerLeft: Ending(reason: left)
    except Exception as problem: Ending(reason: failed, message: problem.msg)
  display.finish
  session.endings.send ending

proc startSession*(files: GameFiles; luck: Random; game: Game;
                   source: InputSource = nil): GameSession =
  ## Start a game. With a `source` the time and what the player does come from there, and not from
  ## the window.
  let exchange = newExchange()
  result = GameSession(exchange: exchange, files: files, luck: luck, game: game,
                       source: if source == nil: exchange else: source)
  result.endings.open
  createThread(result.thread, play, result)

proc send(session: GameSession; input: PlayerInput) = session.exchange.send(input)

proc sendMouse*(session: GameSession; mouse: MouseState) =
  ## The mouse is somewhere else, or its buttons are.
  session.send(PlayerInput(kind: mouseInput, mouse: mouse))

proc sendKey*(session: GameSession; code: uint16) =
  ## A key was pressed: its code in `keyboard.nim`.
  session.send(PlayerInput(kind: keyInput, code: code))

proc takeFolderQuestion*(session: GameSession): Option[string] =
  ## Where a dialog is to begin that the game wants the player to choose a folder in. Asked once.
  session.exchange.takeFolderQuestion

proc sendFolder*(session: GameSession; answer: FolderAnswer) =
  session.send(PlayerInput(kind: folderInput, answer: answer))

proc leave*(session: GameSession) = session.send(PlayerInput(kind: leaveInput))
  ## Let the game be kept and end, as soon as it waits for the player.

proc takeDrawings*(session: GameSession): seq[DrawCommand] = session.exchange.takeDrawings
  ## What was drawn since the last time, up to a whole picture.

proc controls*(session: GameSession): seq[Control] = session.exchange.readControls
  ## What can be clicked now.

proc typing*(session: GameSession): Typing = session.exchange.readTyping
  ## Is the player typing a text, and what was the last letter?

proc silence*(session: GameSession): Duration = session.exchange.silence
  ## For how long the game has been computing without waiting for the player.

proc ending*(session: GameSession): Option[Ending] =
  ## Why the game has ended, if it has.
  if session.ended.isNone:
    let (isThere, ending) = session.endings.tryRecv
    if isThere:
      session.ended = some(ending)
      joinThread(session.thread)
  session.ended
