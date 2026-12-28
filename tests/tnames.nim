## How somebody is named beside another one of the same name.
##
## Needs nothing of the original.

import std/options
import suites
import sim/games
import sim/matches/matches
import ui/names

suite "names in a team":
  test "are there even without a first name":
    var report = MatchReport()
    for (shirt, first, second) in [(1, "", "Akhmedov"), (2, "Radislav", "Akhmedov"),
                                   (3, "Vadim", "Addukhov")]:
      report.match.teams[homeSide].appearances[shirt].wearer = some(PlayerId(shirt))
      report.names[homeSide][shirt] = ReportedName(firstName: first, secondName: second)
    check report.nameWearer(homeSide, 1) == "Akhmedov"
    check report.nameWearer(homeSide, 2) == "R.Akhmedov"
    check report.nameWearer(homeSide, 3) == "Addukhov"
