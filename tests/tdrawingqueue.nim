## The window must get whole pictures, and nothing twice.
##
## Needs nothing of the original.

import std/sequtils
import app/drawing_queue
import ui/draw_commands
import suites

func fill(color: uint8): DrawCommand = DrawCommand(kind: fillCommand, color: color)

func show(): DrawCommand = DrawCommand(kind: showCommand, canvas: shownScreen)

func colors(commands: seq[DrawCommand]): seq[uint8] = commands.mapIt(it.color)

suite "what waits to be painted":
  var queue: DrawingQueue
  queue.init

  test "is given only when the picture is finished":
    queue.add fill(1)
    queue.add show()
    check queue.take.len == 0
    queue.finish
    queue.add fill(2)
    check queue.take.colors == [1'u8, 0]
    check queue.take.len == 0
    queue.finish
    check queue.take.colors == [2'u8]

  test "is given up to what is on the screen while the original computes":
    queue.add fill(3)
    check queue.take(unfinished = true).len == 0
    queue.add show()
    queue.add fill(4)
    check queue.take(unfinished = true).colors == [3'u8, 0]
    check queue.take(unfinished = true).len == 0
    queue.finish
    check queue.take.colors == [4'u8]
