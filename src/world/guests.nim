## Players who are with a team only for a match or for a look at it, as it has too few of its own.

import ../sim/squads
import worlds

func countRealPlayers(world: World): int = world.playerAnnals.len
  ## Players who were made up come after all others, and have no past.

func sendGuestsAway*(world: World) =
  ## Let all teams go on with nobody but their own players.
  for team in world.filledTeams:
    discard world.game.sendGuestsAway(team, world.countRealPlayers)
  world.filledTeams.setLen(0)
  world.game.players.items.setLen(world.countRealPlayers)
