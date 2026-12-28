## Why a game ended.

type
  EndReason* = enum
    returned ## the program came to its end
    exited ## the player has quit
    failed
    left ## the player closed the window
  Ending* = object
    reason*: EndReason
    message*: string
    origin*: string ## where in the program it failed, for whoever looks for the mistake
