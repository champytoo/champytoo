## Small rules that need no game around them.
##
## Needs nothing of the original.

import std/[options, sequtils]
import helpers/suites
import io/records
import sim/[calendar, games, lists, random]
import sim/clubs/finances
import sim/competitions/european_cups
import sim/countries/national_squads
import sim/managers/manager_tables
import sim/matches/contests
import sim/teams/selection
import sim/transfers/worth
import ui/national_squads

# --- Rules ---
# Small rules that need no game around them.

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

suite "the hall of fame":
  func manager(points: int): BestManager = BestManager(points: points)

  test "fills up if nobody came with the game":
    let people = @[manager(5), manager(0), manager(9)]
    check rankBest(@[], people).mapIt(it.points) == @[9, 5]

  test "does not grow when it is full":
    let full = newSeqWith(30, manager(5))
    let best = rankBest(full, @[manager(9), manager(4)])
    check best.len == 30
    check best.countIt(it.points == 9) == 1

suite "the size of a national squad":
  test "can be larger while there is no match, but not for one":
    let club = Club(squadSize: mostNamed)
    check club.answerCallUp(noMatches) == canCallUp
    check club.answerCallUp(nameSquad) == squadIsFull
    check Game().describe(Gathering(task: noMatches), ClubId(1)) == "squad"

suite "the captain":
  test "stays the same if nobody is left who could take over":
    var contest = Contest()
    contest.game.clubs.add Club(captain: 1)
    contest.game.competitions.add Competition()
    contest.match.competition = some(CompetitionId(0))
    contest.team(homeSide).club = some(ClubId(0))
    check contest.ensureCaptain(homeSide, mustBeChosen = true).isNone
    check contest.clubOf(homeSide).captain == 1

# --- Named values ---
# From numbers to named values: in a file, by chance, and one after the other.

suite "named values":
  test "the first one follows the last, also backwards":
    check sunday.after(6) == saturday
    check saturday.turned(1) == sunday
    check sunday.turned(-1) == saturday
    check false.turned(1) and not true.turned(1)

  test "a number that a file should not have is told":
    check 6.meaning(Weekday) == saturday
    check Weekday.numbered(-1).isNone and Weekday.numbered(7).isNone
    try:
      discard 7.meaning(Weekday)
      check false
    except StoredError as error: check error.msg == "there is no Weekday with the number 7"

  test "a ranking of nothing is empty":
    check rankBySwapping(@[]).len == 0
    check rankBySwapping(@[Natural(1), 3, 2]) == @[1, 2, 0]

  test "a choice by chance takes one number, and leaves nothing out":
    var random, alone = Random(state: 1)
    var (heights, fouls): (set[Height], set[Foul]) = ({}, {})
    for i in 1 .. 100:
      let height = random.pick(Height)
      check ord(height) == alone.below(3)
      heights.incl height
      let foul = random.pick(badFoul .. violence)
      check ord(foul) - ord(badFoul) == alone.below(2)
      fouls.incl foul
    check heights == {Height.low .. anyHeight} and fouls == {badFoul, violence}
