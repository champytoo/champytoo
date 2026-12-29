## How people, countries and numbers are named, also when they are not as the original has them.
##
## Needs nothing of the original.

import std/options
import suites
import sim/games
import sim/matches/matches
import ui/[names, wording]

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

suite "the code of a country":
  test "has three whole letters, or fewer when its name is shorter":
    for (name, code) in {"England": "(Eng)", "Česko": "(Čes)", "Åland": "(Åla)", "U": "(U)",
                         "": "()"}:
      var game = Game()
      game.clubs.add Club(englishShortName: name, nation: some(ClubId(0)))
      check game.countryCode(ClubId(0)) == code

  test "is empty for a club without a country":
    var game = Game()
    game.clubs.add Club(englishShortName: "Nowhere")
    check game.countryCode(ClubId(0)) == ""

suite "a number in words":
  test "is in digits when it is too large for words, or negative":
    check spell(99) == "ninety-nine"
    check spell(100) == "100"
    check spell(-1) == "-1"
