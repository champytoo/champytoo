## Drawing teams out of a pot.

import lists, random

func drawOne*(teams: openArray[ClubId]; drawn: var seq[ClubId]; random: var Random;
              pot: openArray[ClubId]): ClubId =
  ## Draw a team that was not drawn yet and is in a pot, which means trying until it is one.
  while true:
    result = teams[random.below(teams.len)]
    if result notin drawn and result in pot: break
  drawn.add result

func drawOne*(teams: openArray[ClubId]; drawn: var seq[ClubId]; random: var Random): ClubId =
  ## Draw a team that was not drawn yet.
  teams.drawOne(drawn, random, pot = teams)

func drawOrder*(teams: openArray[ClubId]; random: var Random): seq[ClubId] =
  ## All teams in an order that chance decides.
  for _ in teams: discard teams.drawOne(result, random)
