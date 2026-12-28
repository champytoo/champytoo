## Small rules that need no game around them.
##
## Needs nothing of the original.

import sim/[amounts, games]
import sim/competitions/european_points
import sim/countries/[call_ups, gatherings, national_squads]
import sim/transfers/worth
import ui/national_squads
import suites

suite "amounts of money":
  test "rounds after each step, as a PC does":
    # A Mac can add a product in one step with the multiplication, which gives another last digit.
    # That has made prices differ by 1000 pounds.
    const portugal = 2.1
    check 15.interpolate(worthOfLevel, portugal) == 27.380952380952387
    check 17.interpolate(worthOfLevel, portugal) == 30.71428571428571

  test "takes an amount a last digit below a round one for that":
    check roundDown(499_999.99999999994) == 500_000
    check roundDown(499_999.9) == 475_000

suite "the points of a country in Europe":
  test "are by those of its clubs that played abroad":
    let atHome = EuropeanSeason()
    check rateCountry([atHome, EuropeanSeason(matches: 2, points: 3)]) == 3000
    check rateCountry([EuropeanSeason(matches: 9, points: 4), atHome,
                       EuropeanSeason(matches: 2, points: 3)]) == 3500
    check rateCountry([atHome]) == 0

suite "the size of a national squad":
  test "can be larger while there is no match, but not for one":
    let club = Club(squadSize: mostNamed)
    check club.answerCallUp(noMatches) == canCallUp
    check club.answerCallUp(nameSquad) == squadIsFull
    check Game().describe(Gathering(task: noMatches), ClubId(1)) == "squad"
