## How good or bad news changes the morale of a player.

import std/options
import ../[players, random]

const
  mostMorale* = 20
  grownUp = 25
  steadyAge = 30

func changeMorale*(player: var Player; change, age: int; motivation: Option[int];
                   random: var Random) =
  ## Raise the morale, or lower it if the change is below 0. The determined do not mind bad news,
  ## good news helps more who is happy anyway, and the young take all harder. `motivation` is that
  ## of the manager, if the computer leads the club: a good one makes it better either way.
  var change = change
  if change < 0 and player.attributes[determination] > random.below(30): change = 0
  if change > 0 and player.morale < random.below(25): change = 0
  if motivation.isSome: change += motivation.get div 20 - 5
  if change == 0: return
  if age < grownUp: change = (steadyAge - age) * change div 5
  let most = random.upTo(change)
  player.morale = clamp(player.morale + random.upTo(most), 1, mostMorale)
