## The way from one picture to the next through a dark screen.
##
## The original did that when another photo was behind the next page. It took fifty steps down and
## fifty up, as fast as the computer could, so nobody knows how long it lasted. This is a guess for
## the computers of 1997. The game does not wait for it: what it draws meanwhile comes when the
## screen is dark.

import std/sequtils
import ../ui/draw_commands

type Fading* = object
  darkness*: float ## from 0 to 1
  waiting: seq[DrawCommand] ## to be painted when it is dark

const fadeTime* = 0.15 ## seconds, down and up again

func isOn*(fading: Fading): bool = fading.darkness > 0 or fading.waiting.len > 0

func isGoingDark*(fading: Fading): bool = fading.waiting.len > 0
  ## Is the picture before still shown?

func takeReady*(fading: var Fading; commands: sink seq[DrawCommand]): seq[DrawCommand] =
  ## What of these new commands, and of those from before, can be painted now.
  if fading.waiting.len == 0 and commands.allIt(it.kind != fadeCommand): return commands
  fading.waiting.add commands
  if fading.darkness < 1: return @[]
  result = move fading.waiting

func goOn*(fading: var Fading; seconds: float) =
  ## Let time go by.
  let change = seconds / fadeTime
  fading.darkness = if fading.waiting.len > 0: min(1, fading.darkness + change)
                    else: max(0, fading.darkness - change)
