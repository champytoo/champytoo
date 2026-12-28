## All that the thread of the game and that of the window share.
##
## The game has a thread of its own, so that the window never waits for it, however long it
## computes. Nothing else of it is ever looked at from outside:
##
## - what the player does goes through a channel, from the window to the game;
## - what is to be painted goes the other way, in a queue that hands out whole pictures only;
## - what can be clicked, which the controller needs, goes with the picture that shows it, so that
##   the window never has the one without the other;
## - whether a text is typed is copied here under a lock, and so is the question for a folder;
## - when the game last began to compute is one number.
##
## The game waits in the channel. So whatever the player does wakes it, also closing the window.

import std/[atomics, locks, monotimes, options, os, times]
import ../ui/[controls, draw_commands, typing]
import drawing_queue, player_input

type
  News* = tuple[drawings: seq[DrawCommand], page: ShownPage]
    ## What was drawn since the last time, up to a whole picture, and what can be clicked on it.
  Exchange* = ref object of InputSource
    inputs: Channel[PlayerInput]
    drawings: DrawingQueue
    busySince: Atomic[int64] ## 0 while the game waits for the player
    turn: Lock ## held to look at the three below or change them
    page: ShownPage
    typing: Typing
    question: Option[string] ## the game wants a folder, and the dialog for it begins in this one
    began: MonoTime

const glance = 4 ## milliseconds between two looks at the channel, while there is a hurry

proc newExchange*(): Exchange =
  result = Exchange(began: getMonoTime())
  result.inputs.open
  result.drawings.init
  initLock(result.turn)
  result.busySince.store(result.began.ticks)

# For the window:

proc send*(exchange: Exchange; input: sink PlayerInput) =
  ## The player has done something.
  exchange.inputs.send input

proc takeNews*(exchange: Exchange): News =
  withLock exchange.turn: result = (exchange.drawings.take, exchange.page)

proc takeDrawings*(exchange: Exchange): seq[DrawCommand] = exchange.takeNews.drawings

proc readControls*(exchange: Exchange): seq[Control] =
  ## What can be clicked now.
  withLock exchange.turn: result = exchange.page.controls

proc readPage*(exchange: Exchange): ShownPage =
  ## The same with where to begin.
  withLock exchange.turn: result = exchange.page

proc readTyping*(exchange: Exchange): Typing =
  withLock exchange.turn: result = exchange.typing

proc takeFolderQuestion*(exchange: Exchange): Option[string] =
  ## Where a dialog is to begin that the game wants the player to choose a folder in. Asked once.
  withLock exchange.turn:
    result = exchange.question
    exchange.question = none(string)

proc silence*(exchange: Exchange): Duration =
  ## For how long the game has been computing.
  let since = exchange.busySince.load
  if since != 0: initDuration(nanoseconds = getMonoTime().ticks - since) else: DurationZero

# For the game:

proc draw*(exchange: Exchange; command: sink DrawCommand) = exchange.drawings.add command

proc finishPicture*(exchange: Exchange) = exchange.drawings.finish
  ## All that was drawn so far makes a whole picture.

proc finishPicture*(exchange: Exchange; page: sink ShownPage) =
  ## The same, with what can be clicked on it.
  withLock exchange.turn:
    exchange.page = page
    exchange.drawings.finish

proc tellTyping*(exchange: Exchange; typing: Typing) =
  withLock exchange.turn: exchange.typing = typing

proc noteWaiting*(exchange: Exchange; isWaiting: bool) =
  ## The game begins to wait for the player, or goes on.
  exchange.busySince.store(if isWaiting: 0 else: getMonoTime().ticks)

method askForFolder*(exchange: Exchange; start: string): bool =
  withLock exchange.turn: exchange.question = some(start)
  true

method time*(exchange: Exchange): Duration = getMonoTime() - exchange.began

method letPass*(exchange: Exchange; time: Duration) =
  let ending = getMonoTime() + time
  while (let rest = ending - getMonoTime(); rest > DurationZero):
    sleep(int(rest.inMilliseconds) + 1)

method next*(exchange: Exchange; patience: Option[Duration]): Option[PlayerInput] =
  if patience.isNone: return some(exchange.inputs.recv)
  let ending = getMonoTime() + patience.get
  while true:
    let (isThere, input) = exchange.inputs.tryRecv
    if isThere: return some(input)
    let rest = ending - getMonoTime()
    if rest <= DurationZero: break
    sleep(min(glance, int(rest.inMilliseconds) + 1))
  none(PlayerInput)
