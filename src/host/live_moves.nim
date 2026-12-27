## Players who sign, come or go because of something that is no deal between clubs: a new manager
## who still plays, a career that ends, a contract that is over.
##
## Other parts of the port ask for this in the middle of their own work, and may have changed the
## game's memory just before. So everybody is looked at again each time.

import ../sim/[games, joining, market, moves, random]
import live_market
export live_market

proc changeNow(live: LiveMarket;
               rule: proc (market: var Market; random: var Random) {.gcsafe.}) =
  live.lookAgain
  live.change(rule)

proc release*(live: LiveMarket; player: PlayerId) =
  ## Let a player go, to look for another club.
  live.changeNow(proc (market: var Market; random: var Random) =
    market.release(player, market.game.freeTransfer.get, live.books))

proc release*(live: LiveMarket; player: PlayerId; wayOut: ClubId) =
  ## Let him go to one of the places for those without a club.
  live.changeNow(proc (market: var Market; random: var Random) =
    market.release(player, wayOut, live.books))

proc endLoan*(live: LiveMarket; player: PlayerId) =
  live.changeNow(proc (market: var Market; random: var Random) =
    market.endLoan(player, live.books))

proc moveToReserves*(live: LiveMarket; player: PlayerId) =
  live.changeNow(proc (market: var Market; random: var Random) =
    market.moveToReserves(player, live.books, random))

proc bringAlong*(live: LiveMarket; player: PlayerId; club: ClubId) =
  ## Let a new manager who still plays come to his club as a player too.
  live.changeNow(proc (market: var Market; random: var Random) =
    market.bringAlong(player, club, live.books, random))

proc changeMorale*(live: LiveMarket; player: PlayerId; change: int) =
  live.changeNow(proc (market: var Market; random: var Random) =
    market.changeMorale(player, change, random))

proc wouldJoin*(live: LiveMarket; invitation: Invitation): bool =
  ## Would a player go to a club?
  live.lookAgain
  live.ask: market.findReluctance(invitation).isNone
