## The port's own game, beside the window. It has a thread of its own, and all that this shares with
## the window is in `exchange.nim`.

import std/[options, times]
import ../io/game_files
import ../sim/random
import ../ui/[controls, display, draw_commands, ending, game_fonts, typing]
import exchange, game_session, photos, player_input, window_display

type
  Game* = proc (display: WindowDisplay) {.gcsafe.}
    ## All of a game, from the front menu until the player quits. `PlayerLeft` goes through it when
    ## they close the window: whoever keeps the game then has to raise it again.
  PortSession* = ref object of GameSession
    exchange: Exchange
    files: GameFiles
    luck: Random
    source: InputSource
    game: Game
    endings: Channel[Ending]
    ended: Option[Ending]
    thread: Thread[PortSession]

proc play(session: PortSession) {.thread.} =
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

proc startPortSession*(files: GameFiles; luck: Random; game: Game;
                       source: InputSource = nil): PortSession =
  ## Start a game. With a `source` the time and what the player does come from there, and not from
  ## the window.
  let exchange = newExchange()
  result = PortSession(exchange: exchange, files: files, luck: luck, game: game,
                       source: if source == nil: exchange else: source)
  result.endings.open
  createThread(result.thread, play, result)

method send(session: PortSession; input: PlayerInput) = session.exchange.send(input)

method takeDrawings(session: PortSession): seq[DrawCommand] = session.exchange.takeDrawings

method controls(session: PortSession): seq[Control] = session.exchange.readControls

method typing(session: PortSession): Typing = session.exchange.readTyping

method silence(session: PortSession): Duration = session.exchange.silence

method ending(session: PortSession): Option[Ending] =
  if session.ended.isNone:
    let (isThere, ending) = session.endings.tryRecv
    if isThere:
      session.ended = some(ending)
      joinThread(session.thread)
  session.ended
