## What a year does to a manager: his name follows what he has reached, and in the end he retires.

import std/options
import games, random

const
  pointsPerFame = 1000
  (leastFame, mostFame) = (1, 200)

func updateReputation*(manager: var Manager) =
  ## A manager becomes known faster than he is forgotten.
  let earned = manager.points div pointsPerFame
  manager.reputation =
    if earned > manager.reputation: min((earned + 2 * manager.reputation) div 3, mostFame)
    else: max((5 * manager.reputation + earned) div 6, leastFame)

func decidesToRetire*(manager: Manager; seasonsBegun: int; random: var Random): bool =
  ## Is it enough after all these years? The best go on for longer, and so does who has a job at a
  ## club. Nobody retires who leads a country or plays himself, and few after the first season.
  const
    (leastYears, anyYears) = (7, 8)
    famePerYear = 30
    yearsForJob = 10
    firstSeasonOdds = 4
  let years = leastYears + manager.reputation div famePerYear +
    (if manager.club.isSome: yearsForJob else: 0)
  manager.yearsInGame >= random.below(anyYears) + years and
    manager.human.isNone and not manager.hasRetired and manager.nationalTeam.isNone and
    (seasonsBegun > 1 or random.isOneIn(firstSeasonOdds))
