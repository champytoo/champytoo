## What the manager of a club can do about a player: one of the club's own, or of another one.

import ../[bugs, games]
import ../teams/squads
import bids, deals, shortlists

export bids, shortlists

# --- Other players ---
# What the manager of a club can do about a player of another one.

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

# --- Own players ---
# What the manager of a club can do about one of its players.

type
  OwnPlayerOption* = enum
    ## With the numbers that their buttons have in the original.
    listForTransfer = 0, listForLoan = 1, freeTransfer = 2, setAskingPrice = 4, removeFromList = 5,
    makeAvailable = 6, offerContract = 7, withdrawOffer = 8, recallFromLoan = 9,
    sendToReserves = 10

const mostSettledForLoan = 50 ## who has played more with his team is needed there

func canRecall(game: Game; player: Player; kept: set[Bug]): bool =
  ## Can a player who is on loan come back? The makers wrote about v2.93 that he can also do so
  ## after the transfer deadline, but it still refuses that.
  let country = game.clubs[player.club.get].nation.get
  player.isOnLoan and player.loanUse != recalled and
    (noLateRecall notin kept or game.clubs[country].isTransferWindowOpen)

func listOwnOptions*(game: Game; id: PlayerId; reservesHaveRoom: bool;
                     kept: set[Bug]): seq[OwnPlayerOption] =
  ## All that can be done now, in the order to show it.
  template player: untyped = game.players[id]
  result = case player.transferStatus
    of undecided: @[listForTransfer, listForLoan, freeTransfer, setAskingPrice]
    of forSale, wantsToGo: @[removeFromList, setAskingPrice, listForLoan, freeTransfer]
    of forLoan: @[removeFromList, listForTransfer, freeTransfer, setAskingPrice]
    of keptByClub: @[makeAvailable, listForTransfer, listForLoan, freeTransfer]
    of released: @[]
  result.add offerContract
  if reservesHaveRoom: result.add sendToReserves
  if player.offer.isSome: result.add withdrawOffer
  if game.canRecall(player, kept): result.add recallFromLoan

func isLeavingAnyway*(player: Player): bool =
  ## Has he asked to leave, and is there no contract to stop him?
  player.transferStatus == wantsToGo and player.isContractOver

func canListForLoan*(player: Player): bool =
  ## Does the board let the club do without him for a while?
  player.hasWorkPermit and player.settled <= mostSettledForLoan
