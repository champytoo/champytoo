## What the original pays to the wrong clubs, or not at all, and the port does not. There is no
## original behind these games.
##
## Needs nothing of the original.

import io/official_files
import offices/[competition_office, competitions_today, doors]
import sim/finances
import ui/[display, game_fonts]
import world/[creation, worlds]
import invented_files, quiet_display, suites

type
  League = object
    ## A league that has not begun, and all that it pays.
    office: CompetitionOffice
    display: Display
    division: CompetitionId
    payments: ref seq[(ClubId, float)]

const scottishMoney = 2.5e5

proc newLeague(country: Country; division: FamousCompetition; kept: set[Bug] = {}): League =
  let world = create(NewWorld(leagues: {country}, random: Random(state: 1997),
                              readOfficial: openOfficial(inventedFolder)))
  let (display, doors, payments) = (newQuietDisplay(readGameFonts().measure), newDoors(),
                                    new seq[(ClubId, float)])
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    payments[].add (team, amount)
  let office = world.newCompetitionOffice(display, doors, kept)
  office.playToday(display) # which begins the season
  payments[].setLen(0)
  League(office: office, display: display, division: world.game.famous[division],
         payments: payments)

suite "money of the leagues":
  test "goes to the Premier Division of Scotland, and not to the First":
    let game = newLeague(scotland, scottishPremier).office.world.game
    let (premier, first) = (game.famous[scottishPremier], game.famous[scottishFirst])
    check game.moneyFor(premier, {}) == scottishMoney
    check game.moneyFor(first, {}) == 0
    check game.moneyFor(premier, {wrongScottishMoney}) == 0
    check game.moneyFor(first, {wrongScottishMoney}) == scottishMoney
