## The money that teams get for how they do.

import ../[clubs, lists]

type
  PrizeReason* = enum
    reachedRound, wonPoints, finishedAt, sharedTitle, wonTitle
  Prize* = object
    amount*: float
    competition*: CompetitionId
    case reason*: PrizeReason
    of reachedRound: round*: int
    of wonPoints:
      points*: int ## of a win or a draw
      matchRound*: int ## that they were won in
    of finishedAt: place*: int ## from 1
    of sharedTitle, wonTitle: discard

func take*(club: var Club; prize: Prize) = club.accounts[prizeMoney] += prize.amount
