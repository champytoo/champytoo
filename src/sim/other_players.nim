## What the manager of a club can do about a player of another one.

import deals, games, squads

type
  OtherPlayerOption* = enum
    approachToBuy, approachForLoan, withdrawBid, adjustBid, endLoan, addToShortlist,
    removeFromShortlist, promote
  Hindrance* = enum
    ## Why a club cannot begin talks about a player, or what others do about him already. The first
    ## that is true counts.
    nothingHinders, windowClosed, alreadyLoaned, sameDivision, tooManyLoans
    unusedHindrance
    hasOwnBid ## of the club
    isInExchange ## that the club is offered by another one
    replacesSame, isExchangedForSame ## somebody else is to take the same place in the team
    hasOthersBid
    isInOthersExchange
  SellerView* = enum
    ## What a club says before it hears an offer.
    listens, deadlinePassed, isPlayerManager
    notForSaleToday, isRival, joinedLately, isKeyPlayer, squadTooSmall, notForLoan
    wantsFortune ## it listens, but only a very large offer helps
  BoardView* = enum
    ## What the boards of both clubs say about a transfer.
    agreed, sellerHasTooMany, buyerHasTooMany, tooLittleMoney, isInjured, noWorkPermit,
    sellerObjects, buyerObjects

func findPlace*(club: Club; player: Option[PlayerId]): Option[int] =
  ## Where a player is on the shortlist of a club, or for none the first free place.
  let place = club.shortlist.find(player)
  if place >= 0: some(place) else: none(int)

func listOtherOptions*(game: Game; team: ClubId; id: PlayerId; bid: Option[(DealStage, Bid)];
                       canPromote: bool): seq[OtherPlayerOption] =
  ## All that can be done now, in the order to show it. `bid` is the one that the team has made.
  template player: untyped = game.players[id]
  let isBorrowed = game.isBorrowed(team, player)
  if game.clubs[team].matchPhase == noMatch:
    if bid.isSome:
      let (stage, own) = bid.get
      result.add withdrawBid
      if own.kind < onLoan and stage == clubDecides and own.answer != some(accepted):
        result.add adjustBid
    elif canPromote: result.add promote
    else:
      result.add approachToBuy
      if player.transferStatus != released and not isBorrowed: result.add approachForLoan
    if isBorrowed: result.add endLoan
  result.add(if game.clubs[team].findPlace(some(id)).isNone: addToShortlist
             else: removeFromShortlist)
