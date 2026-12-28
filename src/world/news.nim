## Pages that the rules have for people, kept until the rules are done. Then whoever reads them can
## look at everything as it is.

import ../sim/random
import ../sim/transfers/[market, moves]
import ../ui/[display, move_news]
import bookkeeping, worlds

type News* = ref object
  messages: seq[Message]

func add*(news: News; message: Message) = news.messages.add message

func tellMoves*(news: News): TellMove =
  ## Keep what the rules of the market tell.
  result = proc (market: var Market; move: MoveNews; random: var Random) =
    news.add market.game.describeMove(move)

proc show*(news: News; display: Display) =
  ## Let everything be read, and forget it.
  let messages = move news.messages
  for message in messages: display.tell(message)
