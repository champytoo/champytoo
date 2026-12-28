## Bids in words.

import ../sim/games
import ../sim/transfers/deals
import money, names

func describeBid*(game: Game; player: PlayerId; bid: Bid): string =
  ## Such as `£1.5M part exchange offer for John Smith of Arsenal`.
  let name = game.players[player].fullName
  let seller = game.players[player].club.get
  case bid.kind
  of onLoan: "approach to sign " & name & " on loan"
  of withoutFee: "approach to sign " & name & " on a free transfer"
  of unlisted, listed, onRequest, contractEnding, asPlayerManager:
    describeAmount(bid.value) & (if bid.exchanges.len > 0: " part exchange" else: "") &
      " offer for " & name &
      (if seller in game.unattached: "" else: " of " & game.clubs[seller].englishLongName)
