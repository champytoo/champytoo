## Games of the original that were imported, for tests that compare them.

import std/options
import world/worlds

func forgetGuests*(world: World): int =
  ## Take the players who were made up for a match out of the squads, or from behind them, and count
  ## them. No report leads to them either: the files do not have them.
  world.formerGuests = @[]
  for report in world.reports.mitems:
    for names in report.names.mitems:
      for name in names.mitems:
        if name.player.isSome and int(name.player.get) >= world.game.players.len:
          name.player = none(PlayerId)
  result = 0
  for club in world.game.clubs.items.mitems:
    for member in club.squad.mitems:
      if member.isSome and int(member.get) >= world.game.players.len:
        member = none(PlayerId)
        inc result
