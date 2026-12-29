## Let the manager of a club decide what to do about a player of another one.

import std/[options, sequtils]
import ../../sim/transfers/other_players
import ../../ui/[bars, bids, display, languages, names, player_options]
import approach_replies, bid_answers, bid_decision, bidding, trade

type Interest = object
  ## Who is interested in whom.
  display: Display
  trade: Trade
  id: PlayerId
  team: ClubId ## that is interested
  own: Option[BidPlace] ## its bid, before the last click

template game(interest: Interest): untyped = interest.trade.game

template deals(interest: Interest): untyped = interest.trade.deals

template player(interest: Interest): untyped = interest.game.players[interest.id]

func name(interest: Interest): string = interest.player.fullName

func surname(interest: Interest): string = interest.player.secondName

func seller(interest: Interest): ClubId = interest.player.club.get

func bid(interest: Interest): Bid =
  ## The one that the team has made.
  interest.deals[interest.own.get.deal].bids[interest.own.get.bid]

proc tell(interest: Interest; title, text: string) =
  interest.display.tell(Message(team: interest.team, title: title, text: text))

proc confirm(interest: Interest; title, question: string): bool =
  interest.display.confirm(Message(team: interest.team, title: title, text: question))

proc setState(interest: Interest; place: BidPlace; state: BidState) =
  ## End a bid.
  interest.deals[place.deal].bids[place.bid].state = state

proc askClub(interest: Interest; place: BidPlace; moment: BidMoment) =
  ## Let the club of the player decide about a bid, and forget the bid if it was refused.
  let isHuman = interest.game.isLedByHuman(interest.seller) or
    interest.game.isReservesOfHuman(interest.seller)
  if isHuman: interest.display.decideAboutBid(interest.trade, place, moment)
  else: interest.display.letClubAnswer(interest.trade, place, moment)
  if interest.deals[place.deal].bids[place.bid].answer == some(refused):
    interest.setState(place, dropped)

proc openDeal(interest: Interest): int =
  ## Begin to talk about the player.
  let trade = interest.trade
  let worth = trade.estimateWorth(interest.id, some(interest.team))
  result = interest.deals.len
  interest.deals.add openDeal(interest.id, worth, trade.random)

proc putOnShortlist(interest: Interest) =
  ## Remember whom the team wants, if there is room.
  interest.trade.look
  template club: untyped = interest.game.clubs[interest.team]
  let free = club.findFreePlace
  if club.findOnShortlist(interest.id).isNone and free.isSome:
    interest.trade.addToShortlist(interest.team, interest.id, free.get)

proc refuseMore(interest: Interest) =
  let club = interest.game.clubs[interest.seller].englishLongName
  interest.tell(tr"No More Offers",
    if interest.player.transferStatus == released:
      tr("{player} is considering no more offers.", player = interest.name)
    else: tr("{club} are considering no more offers for {player}.", club = club,
             player = interest.name))

proc makeBid(interest: Interest; kind: TransferKind) =
  ## Bid for the player, also when others have done so.
  let known = interest.deals.findDeal(interest.id)
  let number = if known.isSome: known.get else: interest.openDeal
  template deal: untyped = interest.deals[number]
  if deal.stage != clubDecides or deal.bids.len >= mostBids:
    interest.refuseMore
    return
  let place = BidPlace(deal: number, bid: deal.bids.len)
  deal.bids.add openBid(interest.team, kind, interest.game.today.get)
  if interest.display.makeOffer(interest.trade, place, isAdjusting = false):
    interest.askClub(place, newBid)
    if deal.bids[place.bid].state == active:
      interest.putOnShortlist
      return
  else: interest.setState(place, dropped)
  interest.trade.dropFinishedBids(number)

func bidKind(player: Player; isLoan: bool): TransferKind =
  ## What a bid for a player is.
  if isLoan: return onLoan
  case player.transferStatus
  of undecided, forLoan: unlisted
  of forSale: listed
  of wantsToGo: onRequest
  of released: withoutFee
  of keptByClub: contractEnding

proc approach(interest: Interest; isLoan: bool) =
  ## Begin talks, unless something is against it.
  let (trade, team) = (interest.trade, interest.team)
  template game: untyped = interest.game
  let wanted = interest.deals.listWanted(team)
  if wanted.len == mostTalks:
    interest.tell(tr"Maximum Approaches",
                  describeTooMany(wanted.mapIt(game.players[it].fullName)))
    return
  let hindrance = trade.findHindrance(team, interest.id, isLoan)
  let reply = game.replyTo(team, interest.id, hindrance)
  if reply.isSome: interest.display.tell(reply.get)
  if hindrance notin {nothingHinders, hasOthersBid}: return
  let refusal = trade.askSeller(interest.id, team, isLoan)
  if refusal.isSome:
    interest.display.tell(game.replyTo(team, interest.id, refusal.get, isLoan))
    return
  if trade.askBoards(interest.id, team) == buyerHasTooMany:
    interest.tell(tr"Maximum Squad",
                  tr("You have reached the maximum squad size of thirty-two players. A player " &
                     "must leave the squad before any transfer can be completed."))
  interest.makeBid(interest.player.bidKind(isLoan))

proc withdraw(interest: Interest) =
  let bid = interest.game.describeBid(interest.id, interest.bid)
  if not interest.confirm(tr"Withdraw Approach", tr("Withdraw your {offer} ?", offer = bid)): return
  interest.tell(tr("{player} Approach Withdrawn", player = interest.surname),
                tr("Your {offer} has now been withdrawn.", offer = bid))
  interest.setState(interest.own.get, withdrawn)
  interest.trade.dropFinishedBids(interest.own.get.deal)

proc adjust(interest: Interest) =
  let place = interest.own.get
  if not interest.display.makeOffer(interest.trade, place, isAdjusting = true): return
  interest.askClub(place, changedBid)
  interest.trade.dropFinishedBids(place.deal)

proc endLoan(interest: Interest) =
  template game: untyped = interest.game
  let club = game.clubs[interest.seller].englishLongName
  if not game.clubs[game.clubs[interest.seller].nation.get].isTransferWindowOpen:
    interest.display.tell(game.tellDeadline(interest.team, interest.seller))
  elif interest.confirm(tr"Terminate Loan",
                        tr("Terminate {player}'s loan and return him to {club} ?",
                           player = interest.name, club = club)):
    interest.tell(tr("{player} Returns", player = interest.surname),
                  tr("{player} has now returned to {club}.", player = interest.name, club = club))
    interest.trade.endLoan(interest.id)

proc addToShortlist(interest: Interest) =
  let place = interest.game.clubs[interest.team].findFreePlace
  if place.isNone:
    interest.tell(tr"Shortlist Full",
                  tr"You already have the maximum of sixteen players on your shortlist.")
    return
  interest.tell(tr("{player} Shortlisted", player = interest.surname),
                tr("{player} has now been added to your shortlist.", player = interest.name))
  interest.trade.addToShortlist(interest.team, interest.id, place.get)

proc removeFromShortlist(interest: Interest) =
  if interest.confirm(tr"Remove From Shortlist",
                      tr("Remove {player} from your shortlist ?", player = interest.name)):
    interest.tell(tr("{player} Removed From Shortlist", player = interest.surname),
                  tr("{player} has now been removed from your shortlist.", player = interest.name))
    interest.trade.removeFromShortlist(interest.team, interest.id)

proc promote(interest: Interest): bool =
  ## Returns whether the player is in the team now.
  result = interest.confirm(tr"Promote To Senior Squad",
                            tr("Promote {player} from the B team to the senior squad ?",
                               player = interest.name))
  if result:
    let club = interest.game.clubs[interest.team].englishLongName
    interest.tell(tr("{player} Promoted", player = interest.surname),
                  tr("{player} has been promoted from the {club} B squad to the first team.",
                     player = interest.name, club = club))
    interest.trade.move(interest.id, interest.team)

proc carryOut(interest: Interest; option: OtherPlayerOption): bool =
  ## Do what was chosen. Returns whether the player belongs to the team now.
  result = false
  case option
  of approachToBuy: interest.approach(isLoan = false)
  of approachForLoan: interest.approach(isLoan = true)
  of withdrawBid: interest.withdraw
  of adjustBid: interest.adjust
  of endLoan: interest.endLoan
  of addToShortlist: interest.addToShortlist
  of removeFromShortlist: interest.removeFromShortlist
  of promote: result = interest.promote

proc canPromote(interest: Interest): bool =
  ## Is he in the reserves of the team, and is there room for him?
  some(interest.seller) == interest.game.clubs[interest.team].reserves and
    interest.trade.askBoards(interest.id, interest.team) == agreed

proc read(display: Display; trade: Trade; id: PlayerId; team: ClubId): Interest =
  trade.look
  result = Interest(display: display, trade: trade, id: id, team: team)
  if result.game.clubs[team].matchPhase == noMatch and
      trade.findHindrance(team, id, isLoan = false) == hasOwnBid:
    result.own = result.deals.findBid(id, team)

proc listOptions(interest: Interest): seq[OtherPlayerOption] =
  let own = if interest.own.isNone: none((DealStage, Bid))
            else: some((interest.deals[interest.own.get.deal].stage, interest.bid))
  interest.game.listOtherOptions(interest.team, interest.id, own,
                                 own.isNone and interest.canPromote)

proc decideAboutOther*(display: Display; trade: Trade; id: PlayerId; team: ClubId) =
  ## Show what can be done about a player of another club until the person leaves the page or has
  ## got him.
  while true:
    let interest = display.read(trade, id, team)
    let options = interest.listOptions
    let hasFee = interest.own.isNone or interest.bid.kind < onLoan
    display.show(otherPlayerPage(display.lettering, interest.game, team, id, options, hasFee))
    let number = display.ask
    if number == doneTarget: return
    for option in options:
      if number == ord(option) and interest.carryOut(option): return
