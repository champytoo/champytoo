## Does the original only wait? It asks for the time or for input again and again when it does,
## which would keep a whole processor busy.

import std/[monotimes, os, times]

type Idleness* = object
  ## Follows how soon after each other its requests of one kind come.
  lastAt: MonoTime
  inARow: int

const
  busyGap = initDuration(milliseconds = 2) ## requests closer than this mean that it only waits
  patience = 20 ## that many such requests in a row, and it may rest
  restTime = 4 ## milliseconds

func note*(idleness: var Idleness; now: MonoTime) =
  ## There was a request.
  if now - idleness.lastAt < busyGap: inc idleness.inARow else: idleness.inARow = 0
  idleness.lastAt = now

func isIdle*(idleness: Idleness): bool =
  ## Has the original done nothing but this for a while?
  idleness.inARow > patience

proc rest*(idleness: var Idleness) =
  ## Let the processor do something else for a moment, which does not count as work.
  sleep(restTime)
  idleness.lastAt = getMonoTime()
