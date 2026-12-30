## Where the original has its routines and what it knows, if more than one module here needs that.
## `src/original_saves/` has the places that are also in a saved game.

import processor

const
  # Routines for drawing, and for what the player does
  readKeyAt* = 0x139E8'u32 ## 0 if there is none
  askControlAt* = 0x13CE0'u32
  isButtonDownAt* = 0x1367C'u32
  hidePointerAt* = 0x13570'u32
  showPointerAt* = 0x13714'u32
  openPageAt* = 0x14D48'u32 ## on the photo with the name of a file
  showProgressAt* = 0x184E4'u32 ## a bar, while something takes long
  fillBoxAt* = 0x18C7C'u32
  drawLineAt* = 0xBD728'u32
  drawTextAt* = 0x1A68C'u32
  keepPageAt* = 0x1B0F4'u32
  putOnPageAt* = 0x1B180'u32
  readTimeAt* = 0x1E404'u32 ## in milliseconds
  printAt* = 0xBE168'u32 ## notes for its makers, on the console
  programTitleAt* = 0x8BC9A0'u32.listed ## which pages have as their heading; here it is ChampyToo's

  # Names and chance
  drawNumberAt* = 0x1E3C8'u32 ## by chance, below `eax`
  restartRandomAt* = 0x1E358'u32
  readClockAt* = 0x1E368'u32
  numberOfNameAt* = 0x1B888'u32 ## for the address of its text, and its kind
  listNamesAt* = 0x66AB4'u32 ## of a kind, for a country

  # The menus and pages
  mainMenuAt* = 0x106F4'u32
  competitionPageAt* = 0x2FC94'u32
  callUpPageAt* = 0x4D038'u32
  describeAbsenceAt* = 0x35E84'u32

  # What a day brings
  startGameAt* = 0x44C94'u32
  startSeasonAt* = 0x46B38'u32
  playTodayAt* = 0x31EE0'u32 ## what competitions do
  passClubDayAt* = 0x7B000'u32
  passPlayerDayAt* = 0x62984'u32
  passJobDayAt* = 0x508E8'u32
  tellNextMatchesAt* = 0x43874'u32
  nameSquadsAt* = 0x4C400'u32 ## of countries
    ## With 1 in `eax` it only sees if a person forgot theirs.
  goShoppingAt* = 0x7BB28'u32 ## for a day; it first tells people of deadlines
  moveMatchesAt* = 0x44414'u32
  playMatchesAt* = 0x53290'u32
  orderTablesAt* = 0x6A028'u32
  goOnWithTalksAt* = 0x7C590'u32
  giveMonthlyAwardsAt* = 0x29CC0'u32
  showMonthlyAwardsAt* = 0x291BC'u32
  giveAnnualAwardsAt* = 0x280AC'u32
  showAnnualAwardsAt* = 0x26558'u32
  finishBelgiumAt* = 0xB9BD0'u32
  finishNetherlandsAt* = 0xB7180'u32
  finishSpainAt* = 0xB465C'u32
  endSeasonAt* = 0x46F38'u32
  planAllSquadsAt* = 0x48504'u32 ## near the end of a season, which takes long
  closeBooksAt* = 0x48690'u32

  # Matches
  settleMatchAt* = 0x2401C'u32
  isAwayAt* = 0x67D98'u32
  findCupBarAt* = 0x67B28'u32
  findBanAt* = 0x67A68'u32

  # Players
  completeAt* = 0x49138'u32 ## makes up what is not known of a player
  beginAt* = 0x4AD28'u32
  injureAt* = 0x65420'u32
  sendAwayAt* = 0x669CC'u32 ## takes the made-up players out of a team again
  findLevelAt* = 0x8A9A0'u32 ## how good a player seems
  loadCareerAt* = 0x3C65C'u32 ## of a player, for the current slot
  saveCareerAt* = 0x3C6E8'u32
  noteSeasonAt* = 0x659AC'u32 ## in the career of a player

  # Clubs
  noteFormAt* = 0x7A020'u32
  countLedTeamsAt* = 0x7A258'u32
  chooseTeamAt* = 0x753A0'u32
  securityAt* = 0x52A64'u32
  demandsAt* = 0x52B54'u32
  engageAt* = 0x52CB8'u32
  dismissAt* = 0x52F30'u32

  # Transfers
  worthAt* = 0x8B8D8'u32
  wageAt* = 0x8C1A8'u32
  wageLimitAt* = 0x8C6B4'u32
  refusalAt* = 0x80344'u32
  reluctanceAt* = 0x80EB0'u32
  demandContractAt* = 0x8CD74'u32
  answerBidAt* = 0x88884'u32 ## for a computer's club, and tell the people whom it concerns
  askHumanAt* = 0x89200'u32 ## about a bid for one of theirs
  transferAt* = 0x86FE0'u32
  releaseAt* = 0x88528'u32
  lendAt* = 0x8827C'u32
  endLoanAt* = 0x88454'u32

const
  # The date
  todaysDayAt* = 0xA4496C'u32.listed
  todaysMonthAt* = 0xA4496E'u32.listed
  todaysYearAt* = 0xA4496F'u32.listed ## since 1900
  todayAt* = [todaysDayAt, todaysMonthAt, todaysYearAt]
  lastSavedAt* = [0xA44974'u32.listed, 0xA44968'u32.listed, 0xA44967'u32.listed]
    ## The day, month and year when the game was saved last.
  weekdayAt* = 0xA44970'u32.listed ## 1 is Sunday
  seasonAt* = 0xA44975'u32.listed ## the year in which it began, since 1900
  firstSeasonAt* = 0xA44976'u32.listed ## the same for the first one of the game
  seasonCountAt* = 0xA44978'u32.listed ## how many have begun
  daysPlayedAt* = 0xA3AF7A'u32.listed

  # The state of the game
  waitsForPlayerAt* = 0xA44961'u32.listed ## whether the days go by only when the player says so
  isCloseSeasonAt* = 0xA44971'u32.listed
  settingUpAt* = 0xA44965'u32.listed ## whether a new game is made
    ## Pages stay open then though nobody plays.
  isMenuOpenAt* = 0xA44966'u32.listed ## the main menu
    ## Otherwise pages close by themselves if nobody plays.
  isSilentAt* = 0xA4495F'u32.listed ## whether no messages are shown; a recorded season can have it
  playedAt* = 0xA448FB'u32.listed ## whether each country's leagues are played, a byte for each
  randomAt* = 0xF6ED8'u32.listed
  slotAt* = 0xA44977'u32.listed ## the number of the place where the game is saved

  # Records
  clubsAt* = 0x585260'u32.listed
  clubSize* = 0x5BA
  clubCountAt* = 0xA3AF6A'u32.listed
  playersAt* = 0x1F3DE0'u32.listed
  playerSize* = 0x168
  playerCountAt* = 0xA3AF32'u32.listed
  humanCountAt* = 0xA4495A'u32.listed
  managerCountAt* = 0xA3AF30'u32.listed
  dealCountAt* = 0xA3AF24'u32.listed
  dealsAt* = 0xA08168'u32.listed
  transferListAt* = 0xF9850'u32.listed
  competitionNumbersAt* = 0xA44904'u32.listed ## where each competition is in the list of all
  careerAt* = 0x19DB78'u32.listed ## of the player whose history was loaded last
  seasonSize* = 24 ## in a career
  contractAt* = 0xA3BCB8'u32.listed ## that a player signs next
  contractSize* = 0x1B
  demandAt* = 0xA41EA0'u32.listed ## the contract that was worked out last
  complaintTextAt* = 0x8BF5B0'u32.listed
  pastAwardsAt* = 0xA3BCD4'u32.listed ## of each season

  # The page
  hiddenPageAt* = 0xA47680'u32.listed ## where the address of the hidden page is
  pagePixelsAt* = 0xA47702'u32.listed
  controlsAt* = 0xA0606C'u32.listed
  levelsAt* = 0xA44C90'u32.listed ## the colors that the page is meant for
  photoStaysAt* = 0xA44981'u32.listed ## whether all pages have the photo of the match behind them
  currentPhotoAt* = 0x97F400'u32.listed
  colorAt* = 0xADFE5C'u32.listed
  penXAt* = 0xADFE62'u32.listed
  penYAt* = 0xADFE64'u32.listed
  fontAt* = 0xF41E4'u32.listed
  leastRoomAt* = 0xADFE52'u32.listed ## no letter takes less; only one page changes it
  fillModeAt* = 0xF41E2'u32.listed
  linePatternAt* = 0xF6C48'u32.listed ## sixteen pixels, those of a 0 are left out
    ## The first one is the lowest bit.
  nameCountAt* = 0xA06068'u32.listed

  spareMemory* = 0x4F00000'u32
    ## Far into the heap, where the original has nothing: tests may put there what it is to work on.
