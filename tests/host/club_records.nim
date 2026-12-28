## What the original notes of the best seasons of clubs.

import sim/lists
import computer, processor

const noteBestAt* = 0x2DE5C'u32

proc noteBest*(computer: Computer; id: ClubId) =
  ## See what a club has done better in this season than ever, and tell the person who leads it.
  computer.call(noteBestAt, {eax: int(id)})
