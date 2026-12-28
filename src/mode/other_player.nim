## Let the manager of a club decide what to do about a player of another one.

import std/[options, sequtils]
import ../sim/other_players
import ../ui/[bars, bids, display, names, player_options]
import approach_replies, bid_answers, bid_decision, bidding, transfer_office

type Interest = object
  ## The player and those around him, as they were before the last click.
  display: Display
  office: TransferOffice
  game: Game
  deals: seq[Deal]
  id: PlayerId
  team: ClubId ## that is interested
  own: Option[BidPlace] ## its bid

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
  var deal = interest.office.readDeals[place.deal]
  deal.bids[place.bid].state = state
  interest.office.storeDeal(place.deal, deal)

proc askClub(interest: Interest; place: BidPlace; moment: BidMoment) =
  ## Let the club of the player decide about a bid, and forget the bid if it was refused.
  let isHuman = interest.game.isLedByHuman(interest.seller) or
    interest.game.isReservesOfHuman(interest.seller)
  if isHuman: interest.display.decideAboutBid(interest.office, place, moment)
  else: interest.display.letClubAnswer(interest.office, place, moment)
  if interest.office.readDeals[place.deal].bids[place.bid].answer == some(refused):
    interest.setState(place, dropped)

proc openDeal(interest: Interest): int =
  ## Begin to talk about the player.
  let office = interest.office
  let worth = office.estimateWorth(interest.id, some(interest.team))
  var random = office.readRandom
  result = interest.deals.len
  office.storeDeal(result, openDeal(interest.id, worth, interest.game.priceLevel, random))
  office.storeRandom(random)

proc putOnShortlist(interest: Interest) =
  ## Remember whom the team wants, if there is room.
  let club = interest.office.readGame.clubs[interest.team]
  let free = club.findFreePlace
  if club.findOnShortlist(interest.id).isNone and free.isSome:
    interest.office.addToShortlist(interest.team, interest.id, free.get)

proc refuseMore(interest: Interest) =
  let club = interest.game.clubs[interest.seller].englishLongName
  interest.tell("No More Offers",
    if interest.player.transferStatus == released: interest.name & " is considering no more offers."
    else: club & " are considering no more offers for " & interest.name & ".")

proc makeBid(interest: Interest; kind: TransferKind) =
  ## Bid for the player, also when others have done so.
  let office = interest.office
  let known = interest.deals.findDeal(interest.id)
  let number = if known.isSome: known.get else: interest.openDeal
  var deal = office.readDeals[number]
  if deal.stage != clubDecides or deal.bids.len >= mostBids:
    interest.refuseMore
    return
  let place = BidPlace(deal: number, bid: deal.bids.len)
  deal.bids.add openBid(interest.team, kind, interest.game.today.get)
  office.storeDeal(number, deal)
  if interest.display.makeOffer(office, place, isAdjusting = false):
    interest.askClub(place, newBid)
    if office.readDeals[number].bids[place.bid].state == active:
      interest.putOnShortlist
      return
  else: interest.setState(place, dropped)
  office.dropFinishedBids(number)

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
  let (office, team) = (interest.office, interest.team)
  template game: untyped = interest.game
  let wanted = interest.deals.listWanted(team)
  if wanted.len == mostTalks:
    interest.tell("Maximum Approaches", describeTooMany(wanted.mapIt(game.players[it].fullName)))
    return
  let hindrance = office.findHindrance(team, interest.id, isLoan)
  let reply = game.replyTo(team, interest.id, hindrance)
  if reply.isSome: interest.display.tell(reply.get)
  if hindrance notin {nothingHinders, hasOthersBid}: return
  let refusal = office.askSeller(interest.id, team, isLoan)
  if refusal.isSome:
    interest.display.tell(game.replyTo(team, interest.id, refusal.get, isLoan))
    return
  if office.askBoards(interest.id, team) == buyerHasTooMany:
    interest.tell("Maximum Squad", "You have reached the maximum squad size of thirty-two " &
      "players. A player must leave the squad before any transfer can be completed.")
  interest.makeBid(interest.player.bidKind(isLoan))

proc withdraw(interest: Interest) =
  let bid = interest.game.describeBid(interest.id, interest.bid)
  if not interest.confirm("Withdraw Approach", "Withdraw your " & bid & " ?"): return
  interest.tell(interest.surname & " Approach Withdrawn",
                "Your " & bid & " has now been withdrawn.")
  interest.setState(interest.own.get, withdrawn)
  interest.office.dropFinishedBids(interest.own.get.deal)

proc adjust(interest: Interest) =
  let place = interest.own.get
  if not interest.display.makeOffer(interest.office, place, isAdjusting = true): return
  interest.askClub(place, changedBid)
  interest.office.dropFinishedBids(place.deal)

proc endLoan(interest: Interest) =
  template game: untyped = interest.game
  let club = game.clubs[interest.seller].englishLongName
  if not game.clubs[game.clubs[interest.seller].nation.get].isTransferWindowOpen:
    interest.display.tell(game.tellDeadline(interest.team, interest.seller))
  elif interest.confirm("Terminate Loan", "Terminate " & interest.name & "'s loan and return " &
                        "him to " & club & " ?"):
    interest.tell(interest.surname & " Returns",
                  interest.name & " has now returned to " & club & ".")
    interest.office.endLoan(interest.id)

proc addToShortlist(interest: Interest) =
  let place = interest.game.clubs[interest.team].findFreePlace
  if place.isNone:
    interest.tell("Shortlist Full",
                  "You already have the maximum of sixteen players on your shortlist.")
    return
  interest.tell(interest.surname & " Shortlisted",
                interest.name & " has now been added to your shortlist.")
  interest.office.addToShortlist(interest.team, interest.id, place.get)

proc removeFromShortlist(interest: Interest) =
  if interest.confirm("Remove From Shortlist",
                      "Remove " & interest.name & " from your shortlist ?"):
    interest.tell(interest.surname & " Removed From Shortlist",
                  interest.name & " has now been removed from your shortlist.")
    interest.office.removeFromShortlist(interest.team, interest.id)

proc promote(interest: Interest): bool =
  ## Returns whether the player is in the team now.
  result = interest.confirm("Promote To Senior Squad", "Promote " & interest.name &
                            " from the B team to the senior squad ?")
  if result:
    let club = interest.game.clubs[interest.team].englishLongName
    interest.tell(interest.surname & " Promoted", interest.name & " has been promoted from the " &
                  club & " B squad to the first team.")
    interest.office.move(interest.id, interest.team)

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
    interest.office.askBoards(interest.id, interest.team) == agreed

proc read(display: Display; office: TransferOffice; id: PlayerId; team: ClubId): Interest =
  result = Interest(display: display, office: office, game: office.readGame,
                    deals: office.readDeals, id: id, team: team)
  if result.game.clubs[team].matchPhase == noMatch and
      office.findHindrance(team, id, isLoan = false) == hasOwnBid:
    result.own = result.deals.findBid(id, team)

proc listOptions(interest: Interest): seq[OtherPlayerOption] =
  let own = if interest.own.isNone: none((DealStage, Bid))
            else: some((interest.deals[interest.own.get.deal].stage, interest.bid))
  interest.game.listOtherOptions(interest.team, interest.id, own,
                                 own.isNone and interest.canPromote)

proc decideAboutOther*(display: Display; office: TransferOffice; id: PlayerId; team: ClubId) =
  ## Show what can be done about a player of another club until the person leaves the page or has
  ## got him.
  while true:
    let interest = display.read(office, id, team)
    let options = interest.listOptions
    let hasFee = interest.own.isNone or interest.bid.kind < onLoan
    display.show(otherPlayerPage(display.lettering, interest.game, team, id, options, hasFee))
    let number = display.ask
    if number == doneTarget: return
    for option in options:
      if number == ord(option) and interest.carryOut(option): return
