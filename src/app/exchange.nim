## All that the thread of the game and that of the window share.

import std/[atomics, locks, monotimes, options, os, times]
import ../ui/[controls, draw_commands, sounds, typing]
import player_input, sdl

# --- Drawing queue ---
# What the game has drawn, on its way from the game's thread to the window's.
#
# The window only gets what makes a whole picture: the game asks for input when it has finished
# one. While it computes for long and asks for nothing, the window can also have what is on the
# screen by then.

type DrawingQueue* = object
  turn: Lock ## held to look at the queue or change it
  commands: seq[DrawCommand]
  finished: int ## how many of them make a whole picture
  shown: int ## how many there were when something last got to the screen

proc init*(queue: var DrawingQueue) =
  ## Prepare the queue to be used by two threads.
  initLock(queue.turn)

proc add*(queue: var DrawingQueue; command: sink DrawCommand) =
  ## The game draws something.
  withLock queue.turn:
    let isOnScreen = command.canvas == shownScreen
    queue.commands.add command
    if isOnScreen: queue.shown = queue.commands.len

proc finish*(queue: var DrawingQueue): bool {.discardable.} =
  ## The game has finished a picture. Is there anything new on it?
  withLock queue.turn:
    result = queue.finished != queue.commands.len
    queue.finished = queue.commands.len

proc take*(queue: var DrawingQueue; unfinished = false): seq[DrawCommand] =
  ## The commands for the next picture, which leave the queue. With `unfinished`, also those for as
  ## much of one as is on the screen.
  result = @[]
  withLock queue.turn:
    let count = if unfinished: max(queue.finished, queue.shown) else: queue.finished
    if count == queue.commands.len: result = move queue.commands
    elif count > 0:
      result = queue.commands[0 ..< count]
      queue.commands = queue.commands[count .. ^1]
    queue.finished = 0
    queue.shown = max(0, queue.shown - count)

# --- Exchange ---
# The game has a thread of its own, so that the window never waits for it, however long it
# computes. Nothing else of it is ever looked at from outside:
#
# - what the player does goes through a channel, from the window to the game;
# - what is to be painted goes the other way, in a queue that hands out whole pictures only;
# - what can be clicked, which the controller needs, goes with the picture that shows it, so that
#   the window never has the one without the other;
# - what is to be heard goes through another channel;
# - whether a text is typed is copied here under a lock, and so is what the window is like;
# - when the game last began to compute is one number.
#
# The game waits in the channel. So whatever the player does wakes it, also closing the window. The
# window sleeps too while nothing happens, as that saves the battery of a handheld, and the game
# wakes it when it has something for it.

type
  News* = tuple[drawings: seq[DrawCommand]; page: ShownPage]
    ## What was drawn since the last time, up to a whole picture, and what can be clicked on it.
  Exchange* = ref object of InputSource
    inputs: Channel[PlayerInput]
    arrivals: SdlSemaphore ## one for each of them, to wait for the next with an end
    sounds: Channel[Sound]
    drawings: DrawingQueue
    busySince: Atomic[int64] ## 0 while the game waits for the player
    turn: Lock ## held to look at what is below or change it
    page: ShownPage
    typing: Typing
    window: WindowState
    screenWish: Option[bool] ## whether to fill the screen, until the window has heard of it
    wake: Wake
    began: MonoTime
  Wake* = proc () {.nimcall, gcsafe, raises: [].} ## wakes the window

proc newExchange*(): Exchange =
  result = Exchange(began: getMonoTime())
  result.inputs.open
  result.arrivals = createSemaphore(0)
  result.sounds.open
  result.drawings.init
  initLock(result.turn)
  result.busySince.store(result.began.ticks)

# --- What the window does with it ---

proc send*(exchange: Exchange; input: sink PlayerInput) =
  ## The player has done something.
  exchange.inputs.send input
  signalSemaphore(exchange.arrivals)

proc wakeWith*(exchange: Exchange; wake: Wake) =
  ## Let the game wake the window like this from now on.
  withLock exchange.turn: exchange.wake = wake

proc takeNews*(exchange: Exchange): News =
  withLock exchange.turn: result = (exchange.drawings.take, exchange.page)

proc takeSounds*(exchange: Exchange): seq[Sound] =
  ## What was to be heard since the last time.
  result = @[]
  while true:
    var (isThere, sound) = exchange.sounds.tryRecv
    if not isThere: return
    result.add move(sound)

proc takeDrawings*(exchange: Exchange): seq[DrawCommand] = exchange.takeNews.drawings

proc readControls*(exchange: Exchange): seq[Control] =
  ## What can be clicked now.
  withLock exchange.turn: result = exchange.page.controls

proc readPage*(exchange: Exchange): ShownPage =
  ## The same with where to begin.
  withLock exchange.turn: result = exchange.page

proc readTyping*(exchange: Exchange): Typing =
  withLock exchange.turn: result = exchange.typing

proc takeScreenWish*(exchange: Exchange): Option[bool] =
  ## Whether the game wants the window to fill the screen, if that is new.
  withLock exchange.turn: result = move exchange.screenWish

proc tell*(exchange: Exchange; window: WindowState) =
  ## What the window is like now. A wish that it has not heard of yet is as good as fulfilled.
  var isOtherDevice = false
  withLock exchange.turn:
    isOtherDevice = window.device != exchange.window.device
    exchange.window = window
    if exchange.screenWish.isSome: exchange.window.fillsScreen = exchange.screenWish.get
  if isOtherDevice: exchange.send PlayerInput(kind: deviceInput, device: window.device)

proc silence*(exchange: Exchange): Duration =
  ## For how long the game has been computing.
  let since = exchange.busySince.load
  if since != 0: initDuration(nanoseconds = getMonoTime().ticks - since) else: DurationZero

# --- What the game does with it ---

proc wakeWindow*(exchange: Exchange) =
  ## There is something for the window.
  var wake: Wake
  withLock exchange.turn: wake = exchange.wake
  if wake != nil: wake()

proc draw*(exchange: Exchange; command: sink DrawCommand) = exchange.drawings.add command

proc play*(exchange: Exchange; sound: sink Sound) =
  exchange.sounds.send sound
  exchange.wakeWindow

proc finishPicture*(exchange: Exchange) =
  ## All that was drawn so far makes a whole picture.
  if exchange.drawings.finish: exchange.wakeWindow

proc finishPicture*(exchange: Exchange; page: sink ShownPage) =
  ## The same, with what can be clicked on it.
  var isNew = false
  withLock exchange.turn:
    isNew = exchange.drawings.finish or page != exchange.page
    exchange.page = page
  if isNew: exchange.wakeWindow

proc tellTyping*(exchange: Exchange; typing: Typing) =
  withLock exchange.turn: exchange.typing = typing

proc readWindow*(exchange: Exchange): WindowState =
  withLock exchange.turn: result = exchange.window

proc fillScreen*(exchange: Exchange; fills: bool) =
  ## Ask the window to fill the screen, or not to do so any more.
  withLock exchange.turn: (exchange.screenWish, exchange.window.fillsScreen) = (some(fills), fills)
  exchange.wakeWindow

proc noteWaiting*(exchange: Exchange; isWaiting: bool) =
  ## The game begins to wait for the player, or goes on.
  exchange.busySince.store(if isWaiting: 0 else: getMonoTime().ticks)

method time*(exchange: Exchange): Duration = getMonoTime() - exchange.began

method letPass*(exchange: Exchange; time: Duration) =
  let ending = getMonoTime() + time
  while (let rest = ending - getMonoTime(); rest > DurationZero):
    sleep(int(rest.inMilliseconds) + 1)

method next*(exchange: Exchange; patience: Option[Duration]): Option[PlayerInput] =
  # What came by the first way below has left its signal, and then this only looks once more.
  if patience.isNone: return some(exchange.inputs.recv)
  let ending = getMonoTime() + patience.get
  while true:
    let (isThere, input) = exchange.inputs.tryRecv
    if isThere: return some(input)
    let rest = ending - getMonoTime()
    if rest <= DurationZero: break
    discard waitSemaphoreTimeout(exchange.arrivals, int32(rest.inMilliseconds) + 1)
  none(PlayerInput)
