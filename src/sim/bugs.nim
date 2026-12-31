## The bugs of the original that ChampyToo does not have, unless a player wants them back.

import std/[math, strutils]

type Bug* = enum
  ## By these names a player or a test can ask to keep one. `docs/FIXES.md` describes all that
  ## matter to a player.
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
  mixedUpHosts = "mixed-up-hosts"
  overflowingTrust = "overflowing-trust"
  overflowingDemands = "overflowing-demands"
  mistakenRetirement = "mistaken-retirement"
  noSpaceForManagers = "no-space-for-managers"
  ignoredSkills = "ignored-skills"
  deadCompetitionButton = "dead-competition-button"
  wrongScottishMoney = "wrong-scottish-money"
  unpaidChampions = "unpaid-champions"
  unevenSharedTitle = "uneven-shared-title"
  forgottenClauses = "forgotten-clauses"
  stuckPrice = "stuck-price"
  wrongClauseWarning = "wrong-clause-warning"
  releasedReserves = "released-reserves"
  miscountedSquads = "miscounted-squads"
  skippedLoanLimit = "skipped-loan-limit"
  lowTechnique = "low-technique"
  extraYoungsters = "extra-youngsters"
  extraCzechPoints = "extra-czech-points"
  noFrenchBreak = "no-french-break"
  wrongDayOfOffer = "wrong-day-of-offer"
  leaningLeft = "leaning-left"
  anderlechtBan = "anderlecht-ban"
  staminaByExperience = "stamina-by-experience"
  blamelessKeepers = "blameless-keepers"
  idleKeepers = "idle-keepers"
  oneSidedFreeKicks = "one-sided-free-kicks"
  reversedPatience = "reversed-patience"
  reluctantManagers = "reluctant-managers"
  strangersAtHome = "strangers-at-home"
  temptingPrices = "tempting-prices"
  forgottenManagers = "forgotten-managers"
  limitOfRelegated = "limit-of-relegated"
  lostTransfers = "lost-transfers"
  forgottenLeagues = "forgotten-leagues"
  changedByLooking = "changed-by-looking"
  penaltiesByDuel = "penalties-by-duel"
  fewRelegated = "few-relegated"
  noNewYearsDay = "no-new-years-day"
  mixedUpPhotos = "mixed-up-photos"
  portugueseTitleCup = "portuguese-title-cup"
  leaderByNumber = "leader-by-number"
  headersOnTheRun = "headers-on-the-run"
  unnoticedEmptyGoal = "unnoticed-empty-goal"
  inheritedBids = "inherited-bids"
  noLateRecall = "no-late-recall"
  loanBlocksClause = "loan-blocks-clause"
  endlessCareers = "endless-careers"
  friendlyCrowds = "friendly-crowds"
  leaversLists = "leavers-lists"
  unlistedInternationals = "unlisted-internationals"
  unsettlingCountries = "unsettling-countries"

const allBugs* = {low(Bug) .. high(Bug)} ## for comparisons with the original

func readKeptBugs*(arguments: openArray[string]): set[Bug] =
  ## What the player asks for on the command line, such as `--keep-bug=wrong-fouler`. Raises a
  ## `ValueError` if that makes no sense.
  const option = "--keep-bug="
  result = {}
  for argument in arguments:
    if not argument.startsWith(option):
      raise newException(ValueError, "unknown option: " & argument)
    result.incl parseEnum[Bug](argument[option.len .. ^1])

# What a number becomes that does not fit where the original keeps it.

func wrapByte*(number: int): int = floorMod(number + 128, 256) - 128
  ## In 8 bits, from -128 to 127.

func wrapShort*(number: int): int = floorMod(number + 0x8000, 0x10000) - 0x8000
  ## The same for 16 bits: whoever would have the most gets less than nothing.
