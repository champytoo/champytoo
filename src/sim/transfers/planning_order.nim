## Which clubs plan their squads for the next season first.

import ../[games, teams]
import market

func canPlan(market: Market; club: ClubId): bool =
  ## Clubs that the computer leads and that can buy players.
  const attractive = 100 ## enough for a club whose league is not played
  let business {.cursor.} = market[club]
  business.isReal and not business.isLedByHuman and not market.game.isNational(club) and
    (business.isPlayed or business.funds > 0 and business.pull >= attractive)

func nextToPlan*(market: Market; hasPlanned: seq[bool]): Option[ClubId] =
  ## The club with the most pull among those that have not planned yet.
  result = none(ClubId)
  for club in market.game.clubs.ids:
    if not hasPlanned[int(club)] and market.canPlan(club) and
        (result.isNone or market[club].pull > market[result.get].pull):
      result = some(club)
