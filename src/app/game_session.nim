## The game, beside the window. It has a thread of its own, and all that this shares with the window
## is in `exchange.nim`.

import std/[options, times]
import ../io/game_files
import ../sim/random
import ../ui/[controls, display, lettering, sounds, typing]
import crashes, exchange, photos, player_input, problems, window_display

export display, News

type
  Game* = proc (display: WindowDisplay) {.gcsafe.}
    ## All of a game, from the front menu until the player quits. `PlayerLeft` goes through it when
    ## they close the window: whoever keeps the game then has to raise it again.
  GameSession* = ref object
    exchange: Exchange
    luck: Random
    source: InputSource
    game: Game
    endings: Channel[Ending]
    ended: Option[Ending]
    thread: Thread[GameSession]

proc playToEnd(session: GameSession): EndReason =
  ## Play until the player quits or leaves. The last picture is shown too.
  let display = newWindowDisplay(session.exchange, session.source,
                                 newPhotos(openGameFiles(""), session.luck),
                                 readGameFonts().measure)
  result = exited
  try: session.game(display)
  except PlayerLeft: result = left
  display.finish

proc play(session: GameSession) {.thread.} =
  ## The game's thread. Whatever happens in it, the window hears of the end.
  coverThread()
  session.endings.send(
    try: Ending(reason: session.playToEnd)
    except Exception as problem:
      Ending(reason: failed, message: problem.msg, origin: problem.findOrigin))
  session.exchange.wakeWindow

proc startSession*(luck: Random; game: Game; window = WindowState();
                   source: InputSource = nil): GameSession =
  ## Start a game for a window. With a `source` the time and what the player does come from there,
  ## and not from the window.
  let exchange = newExchange()
  exchange.tell(window)
  result = GameSession(exchange: exchange, luck: luck, game: game,
                       source: if source == nil: exchange else: source)
  result.endings.open
  createThread(result.thread, play, result)

proc send(session: GameSession; input: PlayerInput) = session.exchange.send(input)

proc sendMouse*(session: GameSession; mouse: MouseState) =
  ## The mouse is somewhere else, or its buttons are.
  session.send(PlayerInput(kind: mouseInput, mouse: mouse))

proc sendKey*(session: GameSession; code: KeyCode) =
  ## A key was pressed.
  session.send(PlayerInput(kind: keyInput, code: code))

proc wakeWith*(session: GameSession; wake: Wake) = session.exchange.wakeWith(wake)
  ## Let the game wake the window when it has something for it.

proc quit*(session: GameSession) = session.send(PlayerInput(kind: quitInput))
  ## Lead the player to the first menu, or from there out of the program, as soon as the game waits
  ## for them.

proc leave*(session: GameSession) = session.send(PlayerInput(kind: leaveInput))
  ## Let the game be kept and end, as soon as it waits for the player.

proc takeNews*(session: GameSession): News = session.exchange.takeNews
  ## What was drawn since the last time, and what can be clicked on it.

proc takeSounds*(session: GameSession): seq[Sound] = session.exchange.takeSounds

proc page*(session: GameSession): ShownPage = session.exchange.readPage
  ## What can be clicked now.

proc typing*(session: GameSession): Typing = session.exchange.readTyping
  ## Is the player typing a text, and what was the last letter?

proc silence*(session: GameSession): Duration = session.exchange.silence
  ## For how long the game has been computing without waiting for the player.

proc reportIfStuck*(session: GameSession; patience = initDuration(seconds = 10)) =
  ## The player has given up waiting for the game. If it has been computing for longer than that,
  ## there may be something wrong with it.
  let time = session.silence
  if time > patience: keepStuck(time, session.thread.lookInto)

proc takeScreenWish*(session: GameSession): Option[bool] = session.exchange.takeScreenWish
  ## Whether the game wants the window to fill the screen, if that is new.

proc tell*(session: GameSession; window: WindowState) = session.exchange.tell(window)
  ## What the window is like now.

proc ending*(session: GameSession): Option[Ending] =
  ## Why the game has ended, if it has.
  if session.ended.isNone:
    let (isThere, ending) = session.endings.tryRecv
    if isThere:
      session.ended = some(ending)
      joinThread(session.thread)
  session.ended
