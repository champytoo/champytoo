## What the managers of a country hear when its clubs may no longer change players, or may again.

import std/options
import ../[calendar, games]
import transfer_windows

type DeadlineNews* = enum
  reopened, twoWeeksLeft, lastDay, passed

func wasOpenYesterday(game: Game; country: ClubId; forgets: bool): bool =
  ## `forgets` looks at yesterday as if today's rule had been in force already, like the original.
  let today = game.today.get
  let yesterday = today.dayBefore
  game.countBidInterval(country, yesterday, if forgets: today else: yesterday) > 0

func findDeadlineNews*(game: Game; country: ClubId; forgetsReopening = false):
                       Option[DeadlineNews] =
  ## What there is to tell today. The original never finds that clubs may change players again.
  template isOpen(days: int): bool =
    game.countBidInterval(country, game.today.get.daysLater(days)) > 0
  let wasOpen = game.wasOpenYesterday(country, forgetsReopening)
  if isOpen(0):
    if not wasOpen: some(reopened)
    elif isOpen(14) and not isOpen(15): some(twoWeeksLeft)
    elif not isOpen(1): some(lastDay)
    else: none(DeadlineNews)
  elif wasOpen: some(passed)
  else: none(DeadlineNews)
