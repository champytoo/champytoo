## The page with all that can be done about a player.

import std/options
import ../sim/[games, own_players]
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

func playerOptionsPage(lettering: Lettering; game: Game; id: PlayerId;
                       items: seq[MenuItem]): Page =
  template club: untyped = game.clubs[game.players[id].club.get]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(game.players[id].fullName)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if items.len > 0: result.addLargeButtons(items)
  result.addDone

func ownPlayerPage*(lettering: Lettering; game: Game; id: PlayerId;
                    options: seq[OwnPlayerOption]): Page =
  ## The page for a player of a club that a person leads. Each button has its option as its number.
  var items: seq[MenuItem]
  for option in options: items.add MenuItem(text: option.describe, number: ord(option))
  playerOptionsPage(lettering, game, id, items)
