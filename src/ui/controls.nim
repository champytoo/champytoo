## What can be clicked on the page that is shown, for whoever plays without a mouse.

import std/options

type
  Turning* = enum
    ## Where a button leads that turns the pages of a screen.
    backward, onward
  Control* = object
    number*: int ## tells it apart
    x*, y*, width*, height*: int
    turning*: Option[Turning]

func middle*(control: Control): tuple[x, y: int] =
  ## The middle of a control.
  (control.x + control.width div 2, control.y + control.height div 2)
