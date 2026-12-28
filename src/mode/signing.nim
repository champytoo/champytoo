## Let a player choose among the contracts that he is offered.

import std/options
import ../sim/likings
import ../ui/[bids, money, names, wording]
import completion, deal_day, exchange_contracts, transfer_office

type Choice = object
  ## What the player thinks so far.
  best: Option[int] ## the number of the bid that he likes most
  points: int ## how much he likes it
  rejected: seq[string] ## the clubs of the others

const mostPlayers = 32 ## in a squad

func wage(day: DealDay): float =
  ## What the player earns without the deal, or would by a new contract with his own club.
  if day.isReleased: 0.0
  elif day.player.offer.isSome: day.player.offer.get.wage
  else: day.player.wage

func explain(day: DealDay; bid: Bid; view: BoardView): string =
  ## Why a bid cannot be carried out, unless a board does not want to.
  let subject = if day.isHuman(bid.club): "You" else: "They"
  let limit = " have reached the maximum squad size of " & mostPlayers.spell & " players."
  case view
  of sellerHasTooMany:
    (if day.isHuman(day.seller) and not day.isHuman(bid.club): "You"
     else: day.clubName(day.seller)) & limit
  of buyerHasTooMany: subject & limit
  of tooLittleMoney: subject & " are unable to afford the cash required for the transfer."
  of isInjured:
    day.player.fullName & " is currently suffering from " & $day.player.injury &
      " and will be out for " & day.player.daysInjured.describeAbsence & "."
  of noWorkPermit: "The Department Of Employment have refused to issue a work permit."
  of agreed, sellerObjects, buyerObjects: ""

proc announceWithdrawal(day: DealDay; bid: Bid; view: BoardView) =
  let description = day.game.describeBid(day.deal.player, bid)
  let news = if day.isHuman(bid.club): "You have been forced to withdraw your " & description
             else: day.clubName(bid.club) & " have withdrawn their " & description
  let team = if day.isHuman(bid.club): bid.club else: day.listener.get
  day.tell(team, day.player.secondName & " Approach Withdrawn",
           news & ". " & day.explain(bid, view))

proc announceVeto(day: DealDay; bid: Bid; view: BoardView) =
  ## Tell the manager whose board does not let them do it.
  let (team, act) =
    if view == sellerObjects: (day.seller, "transfer of " & day.player.fullName & " to " &
                               day.clubName(bid.club))
    else: (bid.club, "purchase of " & day.player.fullName & " from " & day.clubName(day.seller))
  day.tell(team, "Board Veto", "The board have refused to sanction the " & act & " for " &
           describePrice(bid.cash) & ".")

proc announce(day: DealDay; bid: Bid; view: BoardView) =
  ## Say why nothing comes of a bid, if a person is interested in it.
  if not day.isHuman(bid.club) and day.listener.isNone: return
  if view in {sellerObjects, buyerObjects}: day.announceVeto(bid, view)
  else: day.announceWithdrawal(bid, view)

proc judge(day: DealDay; bid: Bid): Option[int] =
  ## How much the player likes a bid, or none if he rejects it.
  let isLoan = bid.kind == onLoan
  if not isLoan and not day.office.hasEnough(day.deal.player, bid.club, bid.contract.get):
    return none(int)
  # What a loan pays is not known. The original looks at a contract that was offered to somebody
  # else before and is still in its memory. A world has none, so there he earns what he does now.
  let gain = if bid.contract.isSome: weighWage(day.wage, bid.contract.get.wage) else: 0
  if not isLoan and not day.office.wouldJoin(day.deal.player, bid.club, isLoan = false, gain):
    return none(int)
  some(gain + day.office.findStanding(bid.club, withFunds = true) +
       day.game.liking(day.deal.player, bid.club) +
       day.office.findHomesickness(day.deal.player, bid.club))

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
    let view = day.office.askBoards(day.place(number), hasScolded)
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
