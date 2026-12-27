## What a day brings to the contract of a player: his work permit, the end of the contract, and the
## new one that his club offers him.

import amounts, complaints, foreigners, market, random, reports, wages, worth

const
  regular = 65 ## how settled a foreigner has to be to stay in England or Scotland
  firstYear = 1997 ## the first permits hold for longer than a year
  neverPlayed = -95
  weekLength = 7
  mostMonthsLeft = 3 ## when it is time for a new contract
  almostAlways = 90 ## how settled a player is whom his club wants to keep for longer
  happier = 5
  lastDayOfContracts = (month: 7, day: 15) ## later nobody waits for an answer

func isAnniversary(player: Player; today: Date): bool =
  ## Is it a year, or several, since he joined his club?
  player.joined.isSome and
    (player.joined.get.month, player.joined.get.day) == (today.month, today.day)

func findEnd(market: Market; player: Player): tuple[isToday: bool, clause: Option[ReleaseClause]] =
  ## Why a contract ends today, if it does: by its date, or by a clause after a bad season.
  if player.isContractOver: return
  if player.contractEnds == some(market.today): return (true, none(ReleaseClause))
  for clause in [relegationRelease, nonPromotionRelease]:
    if clause in player.dueClauses: return (true, some(clause))

func reviewPermit*(market: var Market; id: PlayerId): Outcome =
  ## Once a year the authorities decide whether a foreigner may go on playing.
  template player: untyped = market.game.players[id]
  let club = player.club.get
  if market.findEnd(player).isToday or not player.isAnniversary(market.today) or
      player.nation == market[club].country or not market.game.isForeigner(player, club) or
      not market.isEnglishOrScottish(some(market.countryOfPlay(player))): return
  player.hasWorkPermit = player.settled >= regular or market.today.year == firstYear
  if market[club].isLedByHuman:
    result = reports(if player.hasWorkPermit: permitRenewed else: permitExpired, id, club)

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
  if market.isFreeToGo(player) and
      (market.findComplaint(id, random).isSome or player.transferStatus in {forSale, wantsToGo}):
    if market[club].isLedByHuman: result = leavesForNothing.reports(id, club)
    result.aftermath = isReleased
  elif market[club].isLedByHuman and (reason.isToday and reason.clause.isNone or
      player.schedule mod weekLength == market.today.day mod weekLength):
    result = contractOver.reports(id, club)
    result.report.get.clause = reason.clause

func offerContract(market: Market; id: PlayerId; random: var Random): Contract =
  ## What a club of the computer offers one of its players. A rich one gives him what he wants.
  let club = market.player(id).club.get
  let limit = roundDown(market.limitWage(id, club, random))
  result = market.demandContract(id, club, market.player(id).findLoyalty)
  let riches = float(34_000_000 - 100_000 * market[club].standing) * market.game.priceLevel
  if market[club].funds <= riches: result.wage = min(result.wage, limit)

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

func makeOffer*(market: var Market; id: PlayerId; random: var Random): bool =
  ## Let a club of the computer think of the future. Does it offer a new contract?
  template player: untyped = market.game.players[id]
  let isNeeded = player.isContractOver or player.settled > almostAlways and
    market.today.monthsUntil(player.contractEnds.get(Date(year: 1900))) < mostMonthsLeft
  result = isNeeded and player.transferStatus notin {forSale, released} and
    player.offer.isNone and not market[player.club.get].isLedByHuman
  if result: player.offer = some(market.offerContract(id, random))

func reject(market: var Market; id: PlayerId; random: var Random): Outcome =
  template player: untyped = market.game.players[id]
  let (club, today) = (player.club.get, market.today)
  player.offer = none(Contract)
  market.changeMorale(id, -happier, random)
  let isLate = lastDayOfContracts < (today.month, today.day)
  let isFree = isLate and market.shareLeft(player, player.ageAtContractEnd) == 0
  if not isFree: market.changeMorale(id, -happier, random)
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
      not market.acceptsContract(id, club, player.offer.get, player.findLoyalty):
    return market.reject(id, random)
  player.sign(market.today)
  market.changeMorale(id, happier, random)
  if market[club].isLedByHuman: result = contractSigned.reports(id, club)

func waitForContract*(market: var Market; id: PlayerId; random: var Random) =
  ## Nobody likes to play without one for long.
  const (restlessDays, mostDays) = (14, 28)
  template player: untyped = market.game.players[id]
  if player.transferStatus == released or not player.isContractOver: return
  player.daysOutOfContract = min(player.daysOutOfContract + 1, mostDays)
  if player.daysOutOfContract >= restlessDays: market.changeMorale(id, -happier, random)
