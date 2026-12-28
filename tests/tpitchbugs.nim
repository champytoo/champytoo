## The pitch is the same for the men at the left and at the right, which it is not in the original.
##
## Needs nothing of the original.

import sim/matches/pitch
import sim/teams/formations
import suites

const
  (leftBack, rightBack, goalkeeper) = (1, 5, goalPlace)
  (leftAttacker, rightAttacker) = (26, 30)
  lines = 6

func mirror(place: int): int =
  ## The same place on the other side of the pitch.
  if place == goalPlace: goalPlace else: place + lineWidth + 1 - 2 * ((place - 1) mod lineWidth + 1)

suite "the two sides of the pitch":
  test "are equally near to the own goal":
    for place in 1 .. lines * lineWidth:
      check presence(place, ownGoal, leansLeft = false) ==
        presence(place.mirror, ownGoal, leansLeft = false)
      check presence(place, ownGoal, leansLeft = false) <
        presence(goalkeeper, ownGoal, leansLeft = false)
    check presence(leftBack, ownGoal, leansLeft = true) >
      2 * presence(rightBack, ownGoal, leansLeft = true)

  test "are equally tiring to run on":
    for place in 0 .. lines * lineWidth:
      for run in 0 .. lines * lineWidth:
        check runLength(place, run, leansLeft = false) ==
          runLength(place.mirror, run.mirror, leansLeft = false)
    check runLength(leftAttacker, leftAttacker + 1, leansLeft = true) >
      runLength(rightAttacker, rightAttacker - 1, leansLeft = true)
