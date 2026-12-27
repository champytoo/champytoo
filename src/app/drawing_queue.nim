## What the original has drawn, on its way from the original's thread to the window's.
##
## The window only gets what makes a whole picture: the original asks for input when it has finished
## one. While it computes for long and asks for nothing, the window can also have what is on the
## screen by then.

import std/locks
import ../ui/draw_commands

type DrawingQueue* = object
  turn: Lock ## held to look at the queue or change it
  commands: seq[DrawCommand]
  finished: int ## how many of them make a whole picture
  shown: int ## how many there were when something last got to the screen

proc init*(queue: var DrawingQueue) =
  ## Prepare the queue to be used by two threads.
  initLock(queue.turn)

proc add*(queue: var DrawingQueue; command: sink DrawCommand) =
  ## The original draws something.
  withLock queue.turn:
    let isOnScreen = command.canvas == shownScreen
    queue.commands.add command
    if isOnScreen: queue.shown = queue.commands.len

proc finish*(queue: var DrawingQueue) =
  ## The original has finished a picture.
  withLock queue.turn: queue.finished = queue.commands.len

proc take*(queue: var DrawingQueue; unfinished = false): seq[DrawCommand] =
  ## The commands for the next picture, which leave the queue. With `unfinished`, also those for as
  ## much of one as is on the screen.
  withLock queue.turn:
    let count = if unfinished: max(queue.finished, queue.shown) else: queue.finished
    if count == queue.commands.len: result = move queue.commands
    elif count > 0:
      result = queue.commands[0 ..< count]
      queue.commands = queue.commands[count .. ^1]
    queue.finished = 0
    queue.shown = max(0, queue.shown - count)
