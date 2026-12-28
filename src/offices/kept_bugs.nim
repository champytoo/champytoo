## What the offices do wrongly when a player wants bugs of the original to stay.

import ../sim/[bugs, contests]
import ../world/creation
import own_people
export bugs

const
  bugsInMatches: array[OldMistake, Bug] = [
    foulsForOther: wrongFouler, hushedCrowd: Bug.hushedCrowd, ratedOnce: watchedMatchesDiffer]
  bugsInYear: array[YearMistake, Bug] = [
    forgottenPrime: Bug.forgottenPrime, ignoredSkills: Bug.ignoredSkills,
    markedExchanges: exchangeByTribunal,
    forgottenReopening: silentReopening, keptCancelledOffers: Bug.keptCancelledOffers,
    cutBosmanNews: Bug.cutBosmanNews, wrongDayForUnder21: Bug.wrongDayForUnder21,
    directorsOfCountry: Bug.directorsOfCountry, wrongApproach: Bug.wrongApproach,
    wrongExchangeClub: Bug.wrongExchangeClub, foulPlayAward: Bug.foulPlayAward,
    rareEuropeanMatches: Bug.rareEuropeanMatches, strangersSkills: Bug.strangersSkills,
    mixedUpHosts: Bug.mixedUpHosts, overflowingTrust: Bug.overflowingTrust,
    overflowingDemands: Bug.overflowingDemands, mistakenRetirement: Bug.mistakenRetirement]
  bugsInCreation: array[CreationMistake, Bug] = [
    mixedUpClubs: Bug.mixedUpClubs, mixedUpStartDates: Bug.mixedUpStartDates,
    lostCareers: Bug.lostCareers, wrongCareerYears: Bug.wrongCareerYears,
    forgottenPrime: Bug.forgottenPrime, ignoredSkills: Bug.ignoredSkills,
    overflowingDemands: Bug.overflowingDemands]

func choose[Mistake](bugs: array[Mistake, Bug]; kept: set[Bug]): set[Mistake] =
  result = {}
  for mistake, bug in bugs:
    if bug in kept: result.incl mistake

func inMatches*(kept: set[Bug]): set[OldMistake] = bugsInMatches.choose(kept)

func inYear*(kept: set[Bug]): set[YearMistake] = bugsInYear.choose(kept)
  ## What goes wrong while the days go by.

func inCreation*(kept: set[Bug]): set[CreationMistake] = bugsInCreation.choose(kept)
  ## What a new game has wrong.
