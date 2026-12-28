## What the original pays to the wrong clubs, or not at all, and the port does not. There is no
## original behind these games.
##
## Needs nothing of the original.

import std/options
import io/official_files
import offices/[competition_office, competitions_today, doors, season_outcomes]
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

const
  (premierMoney, scottishMoney) = (5e6, 2.5e5)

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

template club(league: League; line: int): ClubId =
  league.office.tableOf(league.division).lines[line].club

proc pointsOf(league: League; club: ClubId): int =
  ## What the manager of a club has earned.
  template game: untyped = league.office.world.game
  game.managers[game.clubs[club].manager.get].points

proc goUpAsChampion(isPromotedFirst: bool; kept: set[Bug] = {}): tuple[money: float; points: int] =
  ## What a club of England's First Division and its manager get for the title.
  let league = newLeague(england, englishFirst, kept)
  let spot = Spot(competition: league.division, line: 0)
  let club = league.club(0)
  let before = league.pointsOf(club)
  template fate: untyped = league.office.lineOf(spot).fate
  if isPromotedFirst: league.office.winPromotion(league.display, spot, fate)
  league.office.winLeague(league.display, spot, fate)
  league.office.winPromotion(league.display, spot, fate)
  result = (0.0, league.pointsOf(club) - before)
  for (receiver, amount) in league.payments[]:
    check receiver == club
    result.money += amount

suite "money of the leagues":
  test "goes to the Premier Division of Scotland, and not to the First":
    let game = newLeague(scotland, scottishPremier).office.world.game
    let (premier, first) = (game.famous[scottishPremier], game.famous[scottishFirst])
    check game.moneyFor(premier, {}) == scottishMoney
    check game.moneyFor(first, {}) == 0
    check game.moneyFor(premier, {wrongScottishMoney}) == 0
    check game.moneyFor(first, {wrongScottishMoney}) == scottishMoney

  test "is paid once to a champion who goes up, whatever is certain first":
    let titleFirst = goUpAsChampion(isPromotedFirst = false)
    check titleFirst.money == premierMoney
    check titleFirst.points > 0
    check goUpAsChampion(isPromotedFirst = true) == titleFirst
    check goUpAsChampion(isPromotedFirst = false, {unpaidChampions}) == (0.0, titleFirst.points)
    check goUpAsChampion(isPromotedFirst = true, {unpaidChampions}) == (premierMoney, 0)
