## Bids in words.

import ../sim/games
import ../sim/transfers/deals
import languages, money, names

func describeBid*(game: Game; player: PlayerId; bid: Bid): string =
  ## Such as `£1.5M part exchange offer for John Smith of Arsenal`.
  let name = game.players[player].fullName
  let seller = game.players[player].club.get
  case bid.kind
  of onLoan:
    tr("approach to sign {name} on loan", name = name, context = "Your ... has been accepted.")
  of withoutFee:
    tr("approach to sign {name} on a free transfer", name = name,
       context = "Your ... has been accepted.")
  of unlisted, listed, onRequest, contractEnding, asPlayerManager:
    let (amount, club) = (describeAmount(bid.value), game.clubs[seller].englishLongName)
    if seller in game.unattached:
      if bid.exchanges.len == 0:
        tr("{amount} offer for {name}", amount = amount, name = name,
           context = "Your ... has been accepted.")
      else:
        tr("{amount} part exchange offer for {name}", amount = amount, name = name,
           context = "Your ... has been accepted.")
    elif bid.exchanges.len == 0:
      tr("{amount} offer for {name} of {club}", amount = amount, name = name, club = club,
         context = "Your ... has been accepted.")
    else:
      tr("{amount} part exchange offer for {name} of {club}", amount = amount, name = name,
         club = club, context = "Your ... has been accepted.")
