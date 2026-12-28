## What the manager of a club can do about one of its players.

import ../games

type
  OwnPlayerOption* = enum
    listForTransfer = 0, listForLoan = 1, freeTransfer = 2, setAskingPrice = 4, removeFromList = 5,
    makeAvailable = 6, offerContract = 7, withdrawOffer = 8, recallFromLoan = 9,
    sendToReserves = 10

const mostSettledForLoan = 50 ## who has played more with his team is needed there

func canRecall(game: Game; player: Player): bool =
  ## Can a player who is on loan come back? Not while his country lets nobody change clubs.
  let country = game.clubs[player.club.get].nation.get
  player.isOnLoan and player.loanUse != recalled and game.clubs[country].isTransferWindowOpen

func listOwnOptions*(game: Game; id: PlayerId; reservesHaveRoom: bool): seq[OwnPlayerOption] =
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
  if game.canRecall(player): result.add recallFromLoan

func isLeavingAnyway*(player: Player): bool =
  ## Has he asked to leave, and is there no contract to stop him?
  player.transferStatus == wantsToGo and player.isContractOver

func canListForLoan*(player: Player): bool =
  ## Does the board let the club do without him for a while?
  player.hasWorkPermit and player.settled <= mostSettledForLoan
