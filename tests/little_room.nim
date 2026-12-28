## What the original has too little room for, so that the port knows better.

import io/history_layouts
import sim/distances
import world/worlds

proc squeeze*(world: World) =
  ## Forget what the original cannot keep, before a world is compared with one of the original.
  for club in world.game.clubs.items.mitems: club.matchesToProve = wrapByte(club.matchesToProve)
  for annals in world.playerAnnals.items.mitems:
    annals.career.setLen(min(annals.career.len, mostSeasons))
