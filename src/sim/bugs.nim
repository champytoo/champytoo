## The bugs of the original that the port does not have, unless a player wants them back.

type Bug* = enum
  ## By these names a player or a test can ask to keep one. `docs/DIFFERENCES.md` describes them.
  lostNames = "lost-names" ## only the original itself can still have this one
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
  noDutchDraw = "no-dutch-draw"

const pageBugs* = {keptCancelledOffers .. noDutchDraw} ## of what the port does itself
