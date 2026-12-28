## How used players are to their team.

import ../[clubs, players, random]

const
  mostSettled = 100
  patience = 35

func adapt*(adaptation: var int; personality, liking, rating: int; random: var Random) =
  ## A player gets used to a team, faster the better he plays: what he is used to goes down to its
  ## personality, and stays there. Below 0 it starts again from the top.
  let before = adaptation
  adaptation -= (liking + patience) div (random.below(11 - rating) + 2)
  if personality in adaptation + 1 .. before: adaptation = personality
  if adaptation < 0: adaptation += personalities

func settle*(player: var Player) = player.settled = min(mostSettled, player.settled + 5)
  ## Whoever plays feels at home.

func loseTouch*(player: var Player) =
  ## Whoever does not play feels it less and less.
  player.settled = max(-mostSettled, player.settled - max(player.settled div 25 + 1, 1))
