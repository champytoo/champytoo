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
    isEntry*: bool ## of a list, and not a button
    repeats*: bool ## as long as the button is held
  Opening* = object
    ## Where somebody without a mouse begins on a page.
    screen*: string ## Pages with the same one are one screen, on which the selection stays where it
                    ## is. A page without one is like no other.
    start*: Option[int] ## the number of what is selected first, if it is not `Done`
    isHome*: bool ## Whoever comes here begins anew on all other screens too.
  ShownPage* = object
    number*: int ## counts all pages, so that a new one is noticed
    controls*: seq[Control]
    opening*: Opening
    hasCrtLook*: bool ## see `Preference`; the window does it

func middle*(control: Control): tuple[x, y: int] =
  ## The middle of a control.
  (control.x + control.width div 2, control.y + control.height div 2)
