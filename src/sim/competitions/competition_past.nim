## What is known of a competition besides its matches: who won it before, and who is seeded.

import std/options
import ../lists

type
  PastFinal* = object
    ## How a competition ended in one year.
    year*: int
    host*, winner*, runnerUp*: Option[ClubId]
    isShared*: bool ## both have won
  Seed* = object
    team*: ClubId
    group*: int ## the best seeds are the first ones, from 1

func seedsOf*(seeds: openArray[Seed]; group: int): seq[ClubId] =
  result = @[]
  for seed in seeds:
    if seed.group == group: result.add seed.team

func countGroups*(seeds: openArray[Seed]): int =
  result = 0
  for seed in seeds: result = max(result, seed.group)
