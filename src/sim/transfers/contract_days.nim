## What a day brings to the contracts and the loans of players.

import ../random
import ../players/reports
import ../teams/availability
import bids, market, wages, worth

# --- Contract days ---
# What a day brings to the contract of a player: his work permit, the end of the contract, and the
# new one that his club offers him.

const
  regular = 65 ## how settled a foreigner has to be to stay in England or Scotland
  firstYear = 1997 ## the first permits hold for longer than a year
  neverPlayed = -95
  weekLength = 7
  monthsForRenewal* = 3 ## the last ones of a contract, when it is time for a new one
  almostAlways = 90 ## how settled a player is whom his club wants to keep for longer
  happier = 5
  lastDayOfContracts = (month: 7, day: 15) ## later nobody waits for an answer

func isAnniversary(player: Player; today: Date): bool =
  ## Is it a year, or several, since he joined his club?
  player.joined.isSome and
    (player.joined.get.month, player.joined.get.day) == (today.month, today.day)

func findEnd(market: Market; player: Player): tuple[isToday: bool; clause: Option[ReleaseClause]] =
  ## Why a contract ends today, if it does: by its date, or by a clause after a bad season.
  if player.isContractOver: return (false, none(ReleaseClause))
  if player.contractEnds == some(market.today): return (true, none(ReleaseClause))
  for clause in [relegationRelease, nonPromotionRelease]:
    if clause in player.dueClauses: return (true, some(clause))
  (false, none(ReleaseClause))

func reviewPermit*(market: var Market; id: PlayerId): Outcome =
  ## Once a year the authorities decide whether a foreigner may go on playing.
  template player: untyped = market.game.players[id]
  let club = player.club.get
  if market.findEnd(player).isToday or not player.isAnniversary(market.today) or
      player.nation == market[club].country or not market.game.isForeigner(player, club) or
      not market.isEnglishOrScottish(some(market.countryOfPlay(player))): return
  player.hasWorkPermit = player.settled >= regular or market.today.year == firstYear
  if market[club].isLedByHuman:
    reports(if player.hasWorkPermit: permitRenewed else: permitExpired, id, club)
  else: Outcome()

func isFreeToGo(market: Market; player: Player): bool =
  ## Does he not have to wait for a new offer of his club once his contract is over?
  freeOnExpiry in player.clauses or market.shareLeft(player, market.age(player)) == 0 or
    not player.hasWorkPermit or
    player.settled < neverPlayed and not market[player.club.get].isLedByHuman

func endContract*(market: var Market; id: PlayerId; random: var Random): Outcome =
  ## Let a contract end. Who has a reason to leaves at once. Of the others a person hears again each
  ## week.
  template player: untyped = market.game.players[id]
  let club = player.club.get
  let reason = market.findEnd(player)
  if not reason.isToday and not player.isContractOver and market[club].isReal: return
  if player.transferStatus == keptByClub: player.transferStatus = undecided
  if not player.isContractOver: player.daysOutOfContract = 0
  player.isContractOver = true
  result = Outcome()
  if market.isFreeToGo(player) and
      (market.findComplaint(id, random).isSome or player.transferStatus in {forSale, wantsToGo}):
    if market[club].isLedByHuman: result = leavesForNothing.reports(id, club)
    result.aftermath = isReleased
  elif market[club].isLedByHuman and (reason.isToday and reason.clause.isNone or
      player.schedule mod weekLength == market.today.day mod weekLength):
    result = contractOver.reports(id, club)
    result.report.get.clause = reason.clause

func offerContract(market: Market; id: PlayerId; random: var Random): Contract =
  ## What a club of the computer offers one of its players.
  template player: untyped = market.game.players[id]
  market.offerContract(id, player.club.get, player.findOutlook, random)

func sign(player: var Player; today: Date) =
  let offer = player.offer.get
  player.wage = offer.wage
  player.joined = some(today)
  player.contractEnds = offer.ends
  player.bonuses = offer.bonuses
  player.clauses = offer.clauses
  player.dueClauses = {}
  player.isContractOver = false
  player.hasExtended = true
  player.daysOutOfContract = 0
  player.offer = none(Contract)

func signFirstContract*(market: var Market; id: PlayerId; random: var Random) =
  ## Let a newcomer sign with his first club.
  template player: untyped = market.game.players[id]
  player.offer = some(market.offerContract(id, random))
  player.sign(market.today)
  player.hasExtended = false

func makeOffer*(market: var Market; id: PlayerId; random: var Random) =
  ## Let a club of the computer think of the future, and perhaps offer a new contract.
  template player: untyped = market.game.players[id]
  let isNeeded = player.isContractOver or player.settled > almostAlways and
    market.today.monthsUntil(player.contractEnds.get(Date(year: 1900))) < monthsForRenewal
  if isNeeded and player.transferStatus notin {forSale, released} and player.offer.isNone and
      not market[player.club.get].isLedByHuman:
    player.offer = some(market.offerContract(id, random))

func reject(market: var Market; id: PlayerId; random: var Random): Outcome =
  template player: untyped = market.game.players[id]
  let (club, today) = (player.club.get, market.today)
  player.offer = none(Contract)
  market.changeMorale(id, -happier, random)
  let isLate = lastDayOfContracts < (today.month, today.day)
  let isFree = isLate and market.shareLeft(player, player.ageAtContractEnd) == 0
  if not isFree: market.changeMorale(id, -happier, random)
  result = Outcome()
  if market[club].isLedByHuman:
    result = reports(if isFree: leavesByRuling else: contractRejected, id, club)
  if isFree: result.aftermath = isReleased

func answerOffer*(market: var Market; id: PlayerId; random: var Random): Outcome =
  ## Let a player answer an offer. The famous take their time once they are free to go.
  template player: untyped = market.game.players[id]
  if player.offer.isNone or
      player.isContractOver and player.daysOutOfContract < player.reputation div 40 + 2 or
      player.schedule mod weekLength != market.game.daysPlayed mod weekLength: return
  let club = player.club.get
  if market.findComplaint(id, random).isSome or
      not market.acceptsContract(id, club, player.offer.get, player.findOutlook):
    return market.reject(id, random)
  player.sign(market.today)
  market.changeMorale(id, happier, random)
  if market[club].isLedByHuman: contractSigned.reports(id, club) else: Outcome()

func waitForContract*(market: var Market; id: PlayerId; random: var Random) =
  ## Nobody likes to play without one for long.
  const (restlessDays, mostDays) = (14, 28)
  template player: untyped = market.game.players[id]
  if player.transferStatus == released or not player.isContractOver: return
  player.daysOutOfContract = min(player.daysOutOfContract + 1, mostDays)
  if player.daysOutOfContract >= restlessDays: market.changeMorale(id, -happier, random)

# --- Loan days ---
# What a day brings to players on loan, and to those whom their clubs would lend.

const
  adult = 18 ## the oldest that may still be a schoolboy
  endOfLoans = (month: 6, day: 1)

func isWatched(market: Market; player: Player): bool =
  ## Does a person lead one of his two clubs?
  market[player.club.get].isLedByHuman or market[player.loanClub.get].isLedByHuman

func passLoanDay*(market: var Market; id: PlayerId): Outcome =
  ## A club takes back whom another one lets play, as long as players may change clubs. He returns a
  ## day later. In June all return.
  template player: untyped = market.game.players[id]
  if not player.isOnLoan:
    if player.daysAfterLoan > 0: dec player.daysAfterLoan
    return
  let (club, loanClub) = (player.club.get, player.loanClub.get)
  if (market.today.month, market.today.day) == endOfLoans: player.loanUse = recalled
  result = Outcome()
  if player.loanUse == playing and market.country(market[club].country).isTransferWindowOpen:
    player.loanUse = recalled
    if not market[club].isLedByHuman and market[loanClub].isLedByHuman:
      result = isRecalled.reports(id, loanClub)
  elif player.loanUse == recalled:
    if market.isWatched(player):
      result = loanOver.reports(id, if market[club].isLedByHuman: club else: loanClub)
    result.aftermath = returnsFromLoan

func joinReserves*(market: Market; id: PlayerId): Outcome =
  ## A club of the computer gives its reserves whom it would lend.
  template player: untyped = market.game.players[id]
  let club = player.club.get
  let reserves = market.club(club).reserves
  result = Outcome()
  if player.transferStatus == forLoan and reserves.isSome and not market[club].isLedByHuman and
      market.askBoards(id, reserves.get, 0) == agreed:
    result.aftermath = joinsReserves

func leaveReserves*(market: Market; id: PlayerId): Outcome =
  ## Reserves lend nobody. They let go whom they do not need.
  template player: untyped = market.game.players[id]
  result = Outcome()
  if player.transferStatus == forLoan and market.club(player.club.get).isReserveTeam:
    result.aftermath = isReleased

func growUp*(market: var Market; id: PlayerId) =
  ## Schoolboys look for a club once they are old enough.
  template player: untyped = market.game.players[id]
  if player.club == market.game.schoolboy and market.age(player) > adult:
    player.club = market.game.freeTransfer
