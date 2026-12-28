## What the original has too little room for, so that the port knows better.

import io/history_layouts
import original_saves/[career_note_reader, winner_reader]
import sim/clubs/distances
import world/worlds

proc squeeze*(world: World) =
  ## Forget what the original cannot keep, before a world is compared with one of the original.
  for club in world.game.clubs.items.mitems: club.matchesToProve = wrapByte(club.matchesToProve)
  for annals in world.playerAnnals.items.mitems:
    annals.career.setLen(min(annals.career.len, mostSeasons))
  for notes in world.managerNotes.items.mitems: notes.setLen(min(notes.len, mostNotes))
  for campaign in world.campaigns.items.mitems:
    campaign.finals.setLen(min(campaign.finals.len, mostFinals))
