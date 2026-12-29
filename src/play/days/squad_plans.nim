## All clubs think about their squads, for example near the end of a season.

import ../../sim/random
import ../../sim/transfers/[market, planning_order, squad_planning]
import ../../ui/[display, languages]
export market, squad_planning

const clubsPerPage* = 20 ## A page about who is busy takes longer than a club does.

func tellPlanning*(club: ClubId): Message = Message(team: club, title: tr"Shortlisting")

proc planAllSquads*(market: var Market; release: ReleasePlayer; random: var Random;
                    look: proc (club: ClubId) {.gcsafe.} = nil): seq[bool] {.discardable.} =
  ## Let the clubs think about whom to sell, and then about whom to buy. The most attractive ones
  ## come first, and what they plan can change the others. `look` hears of each that will buy.
  ## Returns which clubs have planned.
  result = @[]
  for plan in whomToSell .. whomToBuy:
    result = newSeq[bool](market.game.clubs.len)
    while (let club = market.nextToPlan(result); club.isSome):
      if plan == whomToBuy and look != nil: look(club.get)
      market.planSquad(club.get, plan, release, random)
      result[int(club.get)] = true
