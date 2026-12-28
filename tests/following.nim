## Follow what the original draws while a player goes through its pages.

import std/[random, sequtils]
import host/[computer, disk, drawing, original, original_fonts]
import canvas, player, states, display_twins

type Follower* = ref object
  player*: Player
  canvas*: PlainCanvas ## a copy of all that they get to see, in the original's pixels
  commands*: seq[DrawCommand] ## since somebody last emptied it
  whim: Rand ## the same in each run

const wanderSeed = 1997

proc follow*(state: State): Follower =
  ## Somebody in this state, who has not done anything yet.
  let player = restore(state)
  let follower = Follower(player: player,
                          canvas: newPlainCanvas(player.computer.disk.game.readOriginalFonts),
                          whim: initRand(wanderSeed))
  let reporter = player.computer.followDrawing(proc (command: sink DrawCommand) =
    follower.canvas.carryOut(command)
    follower.commands.add command)
  reporter.reportEverything(player.computer)
  follower

proc followPort*(state: State): Follower =
  ## The same, but what they get to see is drawn by the port's own display. It begins with the next
  ## page.
  let follower = Follower(whim: initRand(wanderSeed))
  let watch = watchWithTwin(proc (twin: Twin) =
    twin.onCommand = proc (command: sink DrawCommand) =
      follower.canvas.carryOut(command)
      follower.commands.add command)
  follower.player = restore(state, OriginalOptions(watch: watch))
  follower.canvas = newPlainCanvas(follower.player.computer.disk.game.readOriginalFonts)
  follower

func safeControls(player: Player): seq[int] =
  ## The controls that do not let days go by.
  let numbers = player.controlNumbers
  let slow = if numbers == mainMenuControls: goOnControl
             elif firstShirtControl in numbers: doneControl
             else: -1
  numbers.filterIt(it != slow)

proc wander*(follower: Follower): int {.discardable.} =
  ## Press one of the controls, and return which.
  result = follower.whim.sample(follower.player.safeControls)
  follower.player.press(result)
