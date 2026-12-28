## What the manager of a club can do about a player of another one.

import ../games
import ../teams/squads
import deals, hindrances, shortlists
export hindrances, shortlists

type
  OtherPlayerOption* = enum
    approachToBuy, approachForLoan, withdrawBid, adjustBid, endLoan, addToShortlist,
    removeFromShortlist, promote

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
  result.add(if game.clubs[team].findOnShortlist(id).isNone: addToShortlist
             else: removeFromShortlist)
