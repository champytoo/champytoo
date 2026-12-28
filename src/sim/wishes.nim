## Players who ask to leave their clubs, or to stay after all.

import complaints, market, random, reports, worth

const
  monthLength = 30
  displeased = -10
  pleased = 5
  mostGrudges = 25
  # How much money keeps a club from selling, at each number of divisions above it.
  enoughMoney = [10_000_000.0, 3_000_000, 500_000, 250_000]

func canAsk(market: Market; player: Player): bool =
  ## Is it a day on which he would ask? He does not in the last year of his contract, as he can go
  ## when it is over.
  let hasTime = player.isContractOver or player.contractEnds.isNone or
                player.contractEnds.get.year != market.today.year
  hasTime and not player.isOnLoan and player.transferStatus in {undecided, forLoan, keptByClub} and
    player.schedule mod monthLength == market.game.daysPlayed mod monthLength

func bearGrudge(market: var Market; player: Player; random: var Random): Option[ManagerId] =
  ## A manager who lets somebody sit on the bench gets a bad name for it.
  result = market.club(player.club.get).manager
  if result.isNone: return
  let grudges = market.game.managers[result.get].grudges + random.below(5)
  market.game.managers[result.get].grudges = min(mostGrudges, grudges)

func isPoor(market: Market; id: PlayerId; random: var Random): bool =
  ## Would the money for him do his club good?
  const share = 0.05
  let club = market.player(id).club.get
  let worth = market.estimateWorth(id, asked, none(ClubId), random)
  let standard = float(market.country(market[club].country).leagueStandard)
  let enough = enoughMoney[market[club].tier] * market.game.priceLevel * standard * share
  market[club].funds < worth and market[club].funds < enough

func isLetGo(market: Market; id: PlayerId; random: var Random): bool =
  ## Does a club of the computer do what he wants? It gives up those who play little, if it does
  ## well without them.
  template player: untyped = market.game.players[id]
  if player.isContractOver or market.isPoor(id, random): return true
  let needed = market.club(player.club.get).recentForm div 2 + 25 + random.below(10)
  player.settled < needed - random.below(10)

func askToLeave(market: var Market; id: PlayerId; complaint: Complaint;
                random: var Random): Outcome =
  template player: untyped = market.game.players[id]
  let club = player.club.get
  let manager = if complaint == wantsToPlay: market.bearGrudge(player, random)
                else: none(ManagerId)
  if market[club].isLedByHuman:
    result = reports(if player.isContractOver: hasToBeListed else: asksToLeave, id, club)
    result.report.get.complaint = complaint
    if player.isContractOver: player.transferStatus = wantsToGo
  elif market.isLetGo(id, random): player.transferStatus = wantsToGo
  else: market.changeMorale(id, displeased, random)
  result.manager = manager

func passWishDay*(market: var Market; id: PlayerId; random: var Random): Outcome =
  ## Let a player think about his club.
  template player: untyped = market.game.players[id]
  let before = random
  let complaint = market.findComplaint(id, random)
  if complaint.isSome and market.canAsk(player):
    return market.askToLeave(id, complaint.get, random)
  # Without chance he would only think the same again.
  let isContent = if random == before: complaint.isNone else: market.isContent(id, random)
  if not isContent or player.transferStatus != wantsToGo or player.isOnLoan: return
  player.transferStatus = undecided
  market.changeMorale(id, pleased, random)
  let club = player.club.get
  if market[club].isLedByHuman: wantsToStay.reports(id, club) else: Outcome()

func answer*(id: PlayerId; club: ClubId; isAllowed: bool): Outcome =
  ## What a person says to somebody who has asked to leave.
  result = reports(if isAllowed: isListed else: isToldToStay, id, club)
  result.aftermath = if isAllowed: accepts else: refuses

func takeAnswer*(market: var Market; id: PlayerId; isAllowed: bool; random: var Random) =
  ## And how the player takes it.
  if isAllowed: market.game.players[id].transferStatus = wantsToGo
  market.changeMorale(id, if isAllowed: pleased else: displeased, random)
