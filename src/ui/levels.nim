## Words for how a player feels and for how well he plays now.

import ../sim/teams/squads
import languages

func describeMorale*(level: range[0 .. highestLevel]): string =
  case level
  of 0: tr("Very Low", context = "how a player feels")
  of 1: tr("Low", context = "how a player feels")
  of 2: tr("Ok", context = "how a player feels")
  of 3: tr("Good", context = "how a player feels")
  of 4: tr("Very Good", context = "how a player feels")
  of 5: tr("Superb", context = "how a player feels")

func describeForm*(level: range[0 .. highestLevel]): string =
  case level
  of 0: tr("Very Poor", context = "how a player plays now")
  of 1: tr("Poor", context = "how a player plays now")
  of 2: tr("Average", context = "how a player plays now")
  of 3: tr("Good", context = "how a player plays now")
  of 4: tr("Very Good", context = "how a player plays now")
  of 5: tr("Superb", context = "how a player plays now")
