## What can be clicked on the page that is shown, for whoever plays without a mouse.

type Control* = object
  number*: int ## tells it apart
  x*, y*, width*, height*: int

func middle*(control: Control): tuple[x, y: int] =
  ## The middle of a control.
  (control.x + control.width div 2, control.y + control.height div 2)
