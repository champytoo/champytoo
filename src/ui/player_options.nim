## The page with all that can be done about a player.

import std/options
import ../sim/games
import ../sim/transfers/[other_players, own_players]
import bars, menu, names, page

func describe(option: OwnPlayerOption): string =
  case option
  of listForTransfer: "Transfer List"
  of listForLoan: "List For Loan"
  of freeTransfer: "Free Transfer"
  of setAskingPrice: "Asking Price"
  of removeFromList: "Remove From List"
  of makeAvailable: "Make Available"
  of offerContract: "Offer New Contract"
  of withdrawOffer: "Withdraw Contract Offer"
  of recallFromLoan: "Recall From Loan"
  of sendToReserves: "Send To B Team"

func describe(option: OtherPlayerOption; player: Player): string =
  case option
  of approachToBuy:
    if player.transferStatus == released: "Approach To Sign" else: "Approach To Buy"
  of approachForLoan: "Approach To Loan"
  of withdrawBid: "Withdraw Offer"
  of adjustBid: "Adjust Offer"
  of endLoan: "Terminate Loan"
  of addToShortlist: "Add To Shortlist"
  of removeFromShortlist: "Take Off Shortlist"
  of promote: "Promote to A squad"

func playerOptionsPage(lettering: Lettering; game: Game; team: ClubId; id: PlayerId;
                       items: seq[MenuItem]): Page =
  template club: untyped = game.clubs[team]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(game.players[id].fullName)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if items.len > 0:
    result.addLargeButtons(items)
    result.opening.start = some(items[0].number)
  result.addDone

func ownPlayerPage*(lettering: Lettering; game: Game; id: PlayerId;
                    options: seq[OwnPlayerOption]): Page =
  ## The page for a player of a club that a person leads. Each button has its option as its number.
  var items: seq[MenuItem]
  for option in options: items.add MenuItem(text: option.describe, number: ord(option))
  playerOptionsPage(lettering, game, game.players[id].club.get, id, items)

func otherPlayerPage*(lettering: Lettering; game: Game; team: ClubId; id: PlayerId;
                      options: seq[OtherPlayerOption]; hasFee: bool): Page =
  ## The same for a player of another club. Without a fee, the team's bid is only an approach.
  var items: seq[MenuItem]
  for option in options:
    let text = if option == withdrawBid and not hasFee: "Withdraw Approach"
               else: option.describe(game.players[id])
    items.add MenuItem(text: text, number: ord(option))
  playerOptionsPage(lettering, game, team, id, items)
