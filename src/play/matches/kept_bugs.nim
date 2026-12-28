## What the rules of a match do wrongly when a player wants bugs of the original to stay.

import ../../sim/bugs
import ../../sim/matches/contests
export bugs

const bugsInMatches: array[OldMistake, Bug] = [
  foulsForOther: wrongFouler, hushedCrowd: Bug.hushedCrowd, ratedOnce: watchedMatchesDiffer,
  leaningLeft: Bug.leaningLeft,
  staminaByExperience: Bug.staminaByExperience, blamelessKeepers: Bug.blamelessKeepers,
  oneSidedFreeKicks: Bug.oneSidedFreeKicks, strangersAtHome: Bug.strangersAtHome]

func inMatches*(kept: set[Bug]): set[OldMistake] =
  result = {}
  for mistake, bug in bugsInMatches:
    if bug in kept: result.incl mistake
