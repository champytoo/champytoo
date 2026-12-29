## Let a player choose among the contracts that he is offered.

import std/options
import ../../sim/players/likings
import ../../ui/[bids, languages, money, names, wording]
import completion, deal_day, exchange_contracts, trade

type Choice = object
  ## What the player thinks so far.
  best: Option[int] ## the number of the bid that he likes most
  points: int ## how much he likes it
  rejected: seq[string] ## the clubs of the others

func wage(day: DealDay): float =
  ## What the player earns without the deal, or would by a new contract with his own club.
  if day.isReleased: 0.0
  elif day.player.offer.isSome: day.player.offer.get.wage
  else: day.player.wage

func explain(day: DealDay; bid: Bid; view: BoardView): string =
  ## Why a bid cannot be carried out, unless a board does not want to.
  let isYours = day.isHuman(bid.club)
  let yourLimit = tr("You have reached the maximum squad size of {number} players.",
                     number = fullSquad.spell)
  case view
  of sellerHasTooMany:
    if day.isHuman(day.seller) and not isYours: yourLimit
    else: tr("{club} have reached the maximum squad size of {number} players.",
             club = day.clubName(day.seller), number = fullSquad.spell)
  of buyerHasTooMany:
    if isYours: yourLimit
    else: tr("They have reached the maximum squad size of {number} players.",
             number = fullSquad.spell)
  of tooLittleMoney:
    if isYours: tr"You are unable to afford the cash required for the transfer."
    else: tr"They are unable to afford the cash required for the transfer."
  of isInjured:
    tr("{player} is currently suffering from {injury} and will be out for {time}.",
       player = day.player.fullName, injury = day.player.injury.trName,
       time = day.player.daysInjured.describeAbsence)
  of noWorkPermit: tr"The Department Of Employment have refused to issue a work permit."
  of agreed, sellerObjects, buyerObjects: ""

proc announceWithdrawal(day: DealDay; bid: Bid; view: BoardView) =
  let description = day.game.describeBid(day.deal.player, bid)
  let news = if day.isHuman(bid.club):
      tr("You have been forced to withdraw your {offer}.", offer = description)
    else: tr("{club} have withdrawn their {offer}.", club = day.clubName(bid.club),
             offer = description)
  let team = if day.isHuman(bid.club): bid.club else: day.listener.get
  day.tell(team, tr("{player} Approach Withdrawn", player = day.player.secondName),
           news & " " & day.explain(bid, view))

proc announceVeto(day: DealDay; bid: Bid; view: BoardView) =
  ## Tell the manager whose board does not let them do it.
  let (name, price) = (day.player.fullName, describePrice(bid.cash))
  if view == sellerObjects:
    day.tell(day.seller, tr"Board Veto",
             tr("The board have refused to sanction the transfer of {player} to {club} for " &
                "{price}.", player = name, club = day.clubName(bid.club), price = price))
  else:
    day.tell(bid.club, tr"Board Veto",
             tr("The board have refused to sanction the purchase of {player} from {club} for " &
                "{price}.", player = name, club = day.clubName(day.seller), price = price))

proc announce(day: DealDay; bid: Bid; view: BoardView) =
  ## Say why nothing comes of a bid, if a person is interested in it.
  if not day.isHuman(bid.club) and day.listener.isNone: return
  if view in {sellerObjects, buyerObjects}: day.announceVeto(bid, view)
  else: day.announceWithdrawal(bid, view)

proc judge(day: DealDay; bid: Bid): Option[int] =
  ## How much the player likes a bid, or none if he rejects it.
  let isLoan = bid.kind == onLoan
  if not isLoan and not day.trade.hasEnough(day.deal.player, bid.club, bid.contract.get):
    return none(int)
  # What a loan pays is not known. The original looks at a contract that was offered to somebody
  # else before and is still in its memory. A world has none, so there he earns what he does now.
  let gain = if bid.contract.isSome: weighWage(day.wage, bid.contract.get.wage) else: 0
  if not isLoan and not day.trade.wouldJoin(day.deal.player, bid.club, isLoan = false, gain):
    return none(int)
  some(gain + day.trade.findStanding(bid.club, withFunds = true) +
       day.game.liking(day.deal.player, bid.club) +
       day.trade.findHomesickness(day.deal.player, bid.club))

proc compare(day: DealDay; choice: var Choice; number: int) =
  ## Let the player think about one more bid. The first of equal ones stays the best.
  template name(bid: int): string = day.game.clubs[day.deal.bids[bid].club].englishShortName
  let points = day.judge(day.deal.bids[number])
  if points.isNone or choice.best.isSome and points.get <= choice.points:
    choice.rejected.add number.name
  else:
    if choice.best.isSome: choice.rejected.add choice.best.get.name
    choice.best = some(number)
    choice.points = points.get

proc chooseBid(day: var DealDay): Choice =
  var hasScolded = false
  result = Choice()
  for number in 0 ..< day.deal.bids.len:
    template own: untyped = day.deal.bids[number]
    day.letExchangesSign(number)
    let view = day.trade.askBoards(day.place(number), hasScolded)
    if view == agreed:
      day.compare(result, number)
      own.state = dropped
    else:
      day.announce(own, view)
      own.state = settled
    day.store

proc letPlayerSign*(day: var DealDay): bool =
  ## A day on which the player thinks about the contracts. Returns whether the deal goes on.
  day.deal.passDay(playerSigns)
  day.store
  if day.deal.isDue(playerSigns):
    let choice = day.chooseBid
    if choice.best.isSome: day.complete(choice.best.get, choice.rejected)
    elif choice.rejected.len > 0: day.announceRejection(choice.rejected)
  day.finish
