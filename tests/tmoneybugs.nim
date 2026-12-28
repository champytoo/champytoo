## What the original pays to the wrong clubs, or not at all, and the port does not. There is no
## original behind these games.
##
## Needs nothing of the original.

import std/options
import io/official_files
import play/doors
import play/competitions/[competitions_today, league_days, organizer, season_outcomes]
import sim/finances
import ui/[display, game_fonts]
import world/[creation, worlds]
import invented_files, quiet_display, suites

type
  League = object
    ## A league that has not begun, and all that it pays.
    organizer: Organizer
    display: Display
    division: CompetitionId
    payments: ref seq[(ClubId, float)]

const
  (premierMoney, scottishMoney) = (5e6, 2.5e5)
  wins = 10

proc newLeague(country: Country; division: FamousCompetition; kept: set[Bug] = {}): League =
  let world = create(NewWorld(leagues: {country}, random: Random(state: 1997),
                              readOfficial: openOfficial(inventedFolder)))
  let (display, doors, payments) = (newQuietDisplay(readGameFonts().measure), newDoors(),
                                    new seq[(ClubId, float)])
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    payments[].add (team, amount)
  let organizer = world.newOrganizer(display, doors, kept)
  organizer.playToday(display) # which begins the season
  payments[].setLen(0)
  League(organizer: organizer, display: display, division: world.game.famous[division],
         payments: payments)

template club(league: League; line: int): ClubId =
  league.organizer.tableOf(league.division).lines[line].club

proc pointsOf(league: League; club: ClubId): int =
  ## What the manager of a club has earned.
  template game: untyped = league.organizer.world.game
  game.managers[game.clubs[club].manager.get].points

proc goUpAsChampion(isPromotedFirst: bool; kept: set[Bug] = {}): tuple[money: float; points: int] =
  ## What a club of England's First Division and its manager get for the title.
  let league = newLeague(england, englishFirst, kept)
  let spot = Spot(competition: league.division, line: 0)
  let club = league.club(0)
  let before = league.pointsOf(club)
  template fate: untyped = league.organizer.lineOf(spot).fate
  if isPromotedFirst: league.organizer.winPromotion(league.display, spot, fate)
  league.organizer.winLeague(league.display, spot, fate)
  league.organizer.winPromotion(league.display, spot, fate)
  result = (0.0, league.pointsOf(club) - before)
  for (receiver, amount) in league.payments[]:
    check receiver == club
    result.money += amount

proc shareTitle(kept: set[Bug] = {}): tuple[clubs: seq[ClubId]; amounts: seq[float]; notes: int] =
  ## Who gets the first two shares if two clubs of Italy have the same points, and in how many
  ## careers of their two managers that is written.
  let league = newLeague(italy, italianFirst, kept)
  for line in league.organizer.tableOf(league.division).lines.mitems: line.points = wins
  league.organizer.payForPlaces(league.division, isShared = true)
  let clubs = [league.club(0), league.club(1)]
  for (club, amount) in league.payments[][0 .. 1]:
    result.clubs.add club
    result.amounts.add amount
  let world = league.organizer.world
  for club in clubs:
    let notes = world.managerNotes[world.game.clubs[club].manager.get]
    if notes.len > 0 and notes[0].event == finishedLeague and notes[0].number == 1:
      inc result.notes
  check result.clubs[0] == clubs[0]

suite "money of the leagues":
  test "goes to the Premier Division of Scotland, and not to the First":
    let game = newLeague(scotland, scottishPremier).organizer.world.game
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

  test "is paid to both clubs that still play for a title":
    let shared = shareTitle()
    check shared.clubs[0] != shared.clubs[1]
    check shared.amounts[0] == shared.amounts[1]
    check shared.notes == 2
    let uneven = shareTitle({unevenSharedTitle})
    check uneven.clubs[0] == uneven.clubs[1]
    check uneven.notes == 1
