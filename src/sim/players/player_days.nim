## A day in the life of a player, step by step, and what people are told about bans.

import std/options
import ../random
import ../transfers/[contract_days, joining, market, shortlists, worth]
import bans, health, morale, reports

export worth.Misjudgement

# --- Ban reports ---
# What people are told about the bans of their players.

const weekend = {sunday, saturday} ## when nobody writes letters

func teamToTell(market: Market; player: Player; kind: BanKind): Option[ClubId] =
  case kind
  of domesticBan, europeanBan: market.clubToTell(player)
  of internationalBan:
    if market[player.nation.get].isLedByHuman: player.nation else: none(ClubId)

func report(market: Market; id: PlayerId; kind: BanKind; what: ReportKind): Outcome =
  ## Something about a ban, for whom it concerns.
  let told = market.teamToTell(market.player(id), kind)
  if told.isNone: return
  result = what.reports(id, told.get)
  result.report.get.ban = kind

func announceBan*(market: var Market; id: PlayerId; kind: BanKind): Outcome =
  ## A new ban is known a day later, or after the weekend.
  template ban: untyped = market.game.players[id].bans[kind]
  if ban.state(market.today) == notBanned or ban.isAnnounced or market.game.weekday in weekend:
    return
  ban.isAnnounced = true
  market.report(id, kind, if ban.matches == ban.latest: suspended else: suspendedLonger)

func beginBan(market: Market; id: PlayerId; kind: BanKind): Outcome =
  template ban: untyped = market.game.players[id].bans[kind]
  if ban.state(market.today) != notBanned and ban.start == some(market.today):
    market.report(id, kind, suspensionBegun)
  else: Outcome()

func endBan(market: var Market; id: PlayerId; kind: BanKind): Outcome =
  template ban: untyped = market.game.players[id].bans[kind]
  if not ban.isOver: return
  ban.isOver = false
  market.report(id, kind, suspensionOver)

# --- Player days ---
# What each step of the day does. Their order is that of `PlayerStep`.

const
  forgottenShare = 40 ## how far a player without a club can fall below what he shows
  youngestContract = 12 ## months, before the club thinks of selling him again

func forget(market: var Market; id: PlayerId) =
  ## Each week people hear less of somebody without a club.
  template player: untyped = market.game.players[id]
  if player.club == market.game.freeTransfer and market.game.weekday == tuesday:
    player.reputation = max(player.reputation - 1, player.usualLevel - forgottenShare)

func changeMood(market: var Market; id: PlayerId; random: var Random) =
  ## Those whom others want do not know what to think. For all, nothing stays as good or bad as it
  ## is.
  template player: untyped = market.game.players[id]
  if market.game.countSuitors(id, market.kept) != 0 and random.isOneIn(7):
    market.changeMorale(id, random.below(10) - 5, random)
  elif random.isOneIn(5):
    market.changeMorale(id, if player.morale > usualMorale: -6 else: 6, random)

func followWorth(market: var Market; id: PlayerId; random: var Random) =
  ## Let his price go slowly to what he is worth, unless his club has set it. That no longer counts
  ## shortly before his contract is over.
  const (daysBefore, share) = (24.0, 0.04) # so that they make 1 with today
  template player: untyped = market.game.players[id]
  let monthsLeft = market.today.monthsUntil(player.contractEnds.get(longAgo))
  if player.isPriceFixed and monthsLeft >= monthsForRenewal: return
  player.isPriceFixed = false
  let worth = market.estimateWorth(id, freeOnContractEnd, none(ClubId), random)
  player.askingPrice = if player.askingPrice == 0: worth
                       else: (player.askingPrice * daysBefore + worth) * share

func reconsider(market: var Market; id: PlayerId) =
  ## A club of the computer does not keep everybody for ever.
  template player: untyped = market.game.players[id]
  let monthsHere = player.joined.get(longAgo).monthsUntil(market.today)
  if player.transferStatus == keptByClub and
      (player.isContractOver or monthsHere >= youngestContract) and
      not market[player.club.get].isLedByHuman:
    player.transferStatus = undecided

func endDay(market: var Market; id: PlayerId; misjudged: set[Misjudgement]; random: var Random) =
  ## What nobody is told of.
  market.growUp(id)
  market.changeMood(id, random)
  market.game.players[id].level = market.game.seemingLevel(market.player(id), misjudged)
  market.followWorth(id, random)
  market.reconsider(id)

func isIdle*(player: Player; step: PlayerStep): bool =
  ## Is there surely nothing to do in a step? Most players have no bans and no loans.
  case step
  of domesticBanStep .. internationalReturnStep:
    let ban = player.bans[step.banKind]
    ban.matches == 0 and not ban.isOver
  of toReservesStep, fromReservesStep: player.transferStatus != forLoan
  of answerStep: player.offer.isNone
  of healthStep, conditionStep, workPermitStep, contractEndStep, offerStep, waitingStep, fameStep,
     wishStep, loanStep, moodStep: false

func takeStep*(market: var Market; id: PlayerId; step: PlayerStep; help: HealthHelp;
               misjudged: set[Misjudgement]; random: var Random): Outcome =
  ## Do one step of a player's day. What is `misjudged` stays wrong.
  result = Outcome()
  case step
  of healthStep: result = market.passHealthDay(id, help, random)
  of conditionStep: market.game.players[id].recover(random)
  of domesticBanStep, europeanBanStep, internationalBanStep:
    result = market.announceBan(id, step.banKind)
  of domesticBanStartStep, europeanBanStartStep, internationalBanStartStep:
    result = market.beginBan(id, step.banKind)
  of domesticReturnStep, europeanReturnStep, internationalReturnStep:
    result = market.endBan(id, step.banKind)
  of workPermitStep: result = market.reviewPermit(id)
  of contractEndStep: result = market.endContract(id, random)
  of offerStep: market.makeOffer(id, random)
  of answerStep: result = market.answerOffer(id, random)
  of waitingStep: market.waitForContract(id, random)
  of toReservesStep: result = market.joinReserves(id)
  of fromReservesStep: result = market.leaveReserves(id)
  of fameStep: market.forget(id)
  of wishStep: result = market.passWishDay(id, random)
  of loanStep: result = market.passLoanDay(id)
  of moodStep: market.endDay(id, misjudged, random)
