## What the original gets wrong about contracts and the prices of players, and the port does not.
## There is no original behind these games.
##
## Needs nothing of the original.

import std/options
import io/official_files
import mode/football_year
import offices/[competition_office, competitions_today, doors, league_ends, playoffs]
import sim/playoffs
import ui/game_fonts
import world/[creation, worlds]
import invented_files, quiet_display, suites

const leavers = {nonPromotionRelease}

proc newWorld(country: Country): World =
  create(NewWorld(leagues: {country}, random: Random(state: 1997),
                  readOfficial: openOfficial(inventedFolder)))

proc newSeason(country: Country; kept: set[Bug]): CompetitionOffice =
  ## The first day of a season. All players may leave if their club is not promoted.
  let (world, doors) = (newWorld(country), newDoors())
  doors.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId; place: int) =
    discard
  let display = newQuietDisplay(readGameFonts().measure)
  result = world.newCompetitionOffice(display, doors, kept)
  result.playToday(display)
  for player in world.game.players.items.mitems:
    (player.clauses, player.isContractOver) = (leavers, false)

proc mayLeave(office: CompetitionOffice; division: FamousCompetition; line: int): bool =
  ## May the players of a club leave now because it has not been promoted?
  let club = office.tableOf(office.world.game.famous[division]).lines[line].club
  let member = office.world.game.clubs[club].squad[0].get
  nonPromotionRelease in office.world.game.players[member].dueClauses

proc endPlayoffs(kept: set[Bug]): CompetitionOffice =
  ## Let the first of the four of England's First Division that play for promotion win.
  result = newSeason(england, kept)
  let (plan, game) = (englishPlayoffPlan, result.world.game)
  let (cup, division) = (game.famous[plan.cup], game.famous[englishFirst])
  template table: untyped = result.tableOf(division)
  for line in table.goUp ..< table.goUp + table.playToGoUp: table.lines[line].fate = inPlayoffs
  result.beginKnockout(cup, plan.finalRound, @[table.lines[table.goUp].club,
                                                table.lines[^1].club])
  result.world.game.competitions[cup].lastMatch = game.today
  result.world.game.today = some(game.today.get.dayAfter)
  result.holdPlayoffs(newQuietDisplay(readGameFonts().measure), plan)

suite "contracts and prices":
  test "let players leave when their club loses the playoffs, but not when it wins them":
    let (now, before) = (endPlayoffs({}), endPlayoffs({forgottenClauses}))
    let first = now.tableOf(now.world.game.famous[englishFirst]).goUp
    for office in [now, before]: check not office.mayLeave(englishFirst, first)
    check now.mayLeave(englishFirst, first + 1)
    check not before.mayLeave(englishFirst, first + 1)

  test "let players leave when their club is not promoted in Spain":
    for kept in [set[Bug]({}), {forgottenClauses}]:
      let office = newSeason(spain, kept)
      office.finishSpain(newQuietDisplay(readGameFonts().measure))
      let table = office.tableOf(office.world.game.famous[spanishSecond])
      for i, line in table.lines:
        if office.world.game.clubs[line.club].isReserveTeam: continue
        check office.mayLeave(spanishSecond, i) == (kept == {} and line.fate != goesUp)
