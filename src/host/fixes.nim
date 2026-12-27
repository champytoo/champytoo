## Bugs of the original that are fixed while it still runs.

import computer, guest_memory, layout, processor

type Bug* = enum
  ## By these names a player or a test can ask to keep one.
  lostNames = "lost-names" ## in what the original still does, but not in restoring
  keptCancelledOffers = "kept-cancelled-offers"
  wrongExchangeClub = "wrong-exchange-club"
  cutBosmanNews = "cut-bosman-news"
  wrongSearchAges = "wrong-search-ages"
  wrongTransferYear = "wrong-transfer-year"
  exchangeByTribunal = "exchange-by-tribunal"
  wrongFouler = "wrong-fouler"
  hushedCrowd = "hushed-crowd"
  namelessMood = "nameless-mood"
  emptyCareerPage = "empty-career-page"
  wrongSpaceMessage = "wrong-space-message"
  joinedGameTitle = "joined-game-title"
  silentReopening = "silent-reopening"
  wrongPlaceEndings = "wrong-place-endings"
  wrongDayForUnder21 = "wrong-day-for-under-21"
  wrongApproach = "wrong-approach"
  directorsOfCountry = "directors-of-country"
  rareEuropeanMatches = "rare-european-matches"
  foulPlayAward = "foul-play-award"
  forgottenJuly = "forgotten-july"
  watchedMatchesDiffer = "watched-matches-differ"
  commentTraces = "comment-traces"
  lateSigningsCupTied = "late-signings-cup-tied"
  strangersSkills = "strangers-skills"
  bannedHolderPlays = "banned-holder-plays"
  mixedUpStartDates = "mixed-up-start-dates"
  lostCareers = "lost-careers"
  forgottenRecordTransfer = "forgotten-record-transfer"
  mixedUpClubs = "mixed-up-clubs"
  forgottenPrime = "forgotten-prime"
  wrongCareerYears = "wrong-career-years"

const
  pageBugs* = {keptCancelledOffers .. wrongCareerYears} ## of what the port does itself

  nameCount = 0xA06068'u32.listed
  widenNameNumber = 0x1BA6B'u32
  widenSize = 3 ## bytes of the instruction there

proc widenName(computer: Computer) =
  ## Look up a name by its whole number. The original takes the number as signed, so that names from
  ## 32768 on turned into other texts or none when a save was restored. The number for "not found"
  ## stays negative.
  let number = computer.processor[ax]
  let isKnown = number < computer.memory.read(nameCount, uint32)
  computer.processor[edx] = if isKnown or number < 0x8000: number else: number or 0xFFFF0000'u32
  computer.processor[eip] = computer.processor[eip] + widenSize

proc fixBugs*(computer: Computer; kept: set[Bug]) =
  ## Fix every bug but those to be kept.
  if lostNames notin kept: computer.onReaching(widenNameNumber, widenName)
