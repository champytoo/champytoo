## What the original gets wrong about the squads of clubs and countries, and the port does not.
## There is no original behind these games.
##
## Needs nothing of the original.

import std/options
import io/official_files
import offices/own_people
import sim/[loan_days, reports]
import ui/game_fonts
import world/[creation, worlds]
import invented_files, quiet_display, suites

const
  someone = PlayerId(0)
  buyer = ClubId(592)

proc newPeople(country: Country; kept: set[Bug]): OwnPeople =
  ## The people of a new game.
  let world = create(NewWorld(leagues: {country}, random: Random(state: 1997),
                              readOfficial: openOfficial(inventedFolder)))
  newPeople(world, newQuietDisplay(readGameFonts().measure), kept)

template game(people: OwnPeople): untyped = people.world.game

proc joinReserves(kept: set[Bug]): bool =
  ## Do the reserves keep a player whom his club wanted to lend?
  let people = newPeople(spain, kept)
  let club = people.game.players[someone].club.get
  people.game.clubs[club].reserves = some(buyer)
  people.game.clubs[buyer].isReserveTeam = true
  people.game.players[someone].transferStatus = forLoan
  people.onNewMarket:
    people.market.moveToReserves(someone, people.books, people.random)
    result = people.market.leaveReserves(someone).aftermath != isReleased

suite "bugs about squads":
  test "do not let the reserves release whom the club would lend":
    check joinReserves({})
    check not joinReserves({releasedReserves})
