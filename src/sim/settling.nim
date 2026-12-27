## How used players are to their team.

import players, random

const
  mostSettled = 100
  wholeTune = 256
  patience = 35

func attune*(tune: var int; whim, liking, rating: int; random: var Random) =
  ## A player gets used to a team, faster the better he plays: his tune goes down to its whim, and
  ## stays there. Below 0 it starts again from the top.
  let before = tune
  tune -= (liking + patience) div (random.below(11 - rating) + 2)
  if whim in tune + 1 .. before: tune = whim
  if tune < 0: tune += wholeTune

func settle*(player: var Player) = player.settled = min(mostSettled, player.settled + 5)
  ## Whoever plays feels at home.

func loseTouch*(player: var Player) =
  ## Whoever does not play feels it less and less.
  player.settled = max(-mostSettled, player.settled - max(player.settled div 25 + 1, 1))
