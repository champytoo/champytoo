## A day in the life of a player, step by step.

import ban_reports, contract_days, health, health_days, impression, loan_days, market,
    random, reports, wishes, worth

const
  usualMorale = 10
  forgottenShare = 40 ## how far a player without a club can fall below what he shows
  youngestContract = 12 ## months, before the club thinks of selling him again
  mostMonthsLeft = 3

func forget(market: var Market; id: PlayerId) =
  ## Each week people hear less of somebody without a club.
  template player: untyped = market.game.players[id]
  if player.club == market.game.freeTransfer and market.game.weekday == tuesday:
    player.reputation = max(player.reputation - 1, player.usualLevel - forgottenShare)

func changeMood(market: var Market; id: PlayerId; random: var Random) =
  ## Those whom others want do not know what to think. For all, nothing stays as good or bad as it
  ## is.
  template player: untyped = market.game.players[id]
  if player.suitors != 0 and random.isOneIn(7):
    market.changeMorale(id, random.below(10) - 5, random)
  elif random.isOneIn(5):
    market.changeMorale(id, if player.morale > usualMorale: -6 else: 6, random)

func followWorth(market: var Market; id: PlayerId; random: var Random) =
  ## Let his price go slowly to what he is worth, unless his club has set it. That no longer counts
  ## shortly before his contract is over.
  const (daysBefore, share) = (24.0, 0.04) # so that they make 1 with today
  template player: untyped = market.game.players[id]
  let monthsLeft = market.today.monthsUntil(player.contractEnds.get(Date(year: 1900)))
  if player.isPriceFixed and monthsLeft >= mostMonthsLeft: return
  player.isPriceFixed = false
  let worth = market.estimateWorth(id, freeOnContractEnd, none(ClubId), random)
  player.askingPrice = if player.askingPrice == 0: worth
                       else: (player.askingPrice * daysBefore + worth) * share

func reconsider(market: var Market; id: PlayerId) =
  ## A club of the computer does not keep everybody for ever.
  template player: untyped = market.game.players[id]
  let monthsHere = player.joined.get(Date(year: 1900)).monthsUntil(market.today)
  if player.transferStatus == keptByClub and
      (player.isContractOver or monthsHere >= youngestContract) and
      not market[player.club.get].isLedByHuman:
    player.transferStatus = undecided

func endDay(market: var Market; id: PlayerId; forgetsPrime: bool; random: var Random) =
  ## What nobody is told of.
  market.growUp(id)
  market.changeMood(id, random)
  market.game.players[id].level = market.game.seemingLevel(market.player(id), forgetsPrime)
  market.followWorth(id, random)
  market.reconsider(id)

func isIdle*(player: Player; step: DayStep): bool =
  ## Is there surely nothing to do in a step? Most players have no bans and no loans.
  case step
  of domesticBanStep .. internationalReturnStep:
    let ban = player.bans[step.banKind]
    ban.matches == 0 and not ban.isOver
  of toReservesStep, fromReservesStep: player.transferStatus != forLoan
  of answerStep: player.offer.isNone
  of healthStep, conditionStep, workPermitStep, contractEndStep, offerStep, waitingStep, fameStep,
     wishStep, loanStep, moodStep: false

func takeStep*(market: var Market; id: PlayerId; step: DayStep; help: HealthHelp;
               forgetsPrime: bool; random: var Random): Outcome =
  ## Do one step of a player's day. `forgetsPrime` keeps a mistake, see `seemingLevel`.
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
  of offerStep:
    if market.makeOffer(id, random): result.affected.add id # the offer stays on record
  of answerStep: result = market.answerOffer(id, random)
  of waitingStep: market.waitForContract(id, random)
  of toReservesStep: result = market.joinReserves(id)
  of fromReservesStep: result = market.leaveReserves(id)
  of fameStep: market.forget(id)
  of wishStep: result = market.passWishDay(id, random)
  of loanStep: result = market.passLoanDay(id)
  of moodStep: market.endDay(id, forgetsPrime, random)
