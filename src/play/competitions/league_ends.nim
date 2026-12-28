## What some leagues only settle on the last day of the season: in Spain, where reserve teams play
## with the others, and in the Netherlands and Belgium after their playoffs.

import std/options
import ../../sim/competitions/league_verdicts
import ../../ui/display
import league_days, organizer, season_outcomes

template division(organizer: Organizer; name: FamousCompetition): CompetitionId =
  organizer.game.famous[name]

proc findClub(organizer: Organizer; division: CompetitionId; club: ClubId): Option[Spot] =
  ## Where a club is in the table of a division.
  for i, line in organizer.tableOf(division).lines:
    if line.club == club: return some(Spot(competition: division, line: i))
  none(Spot)

proc promoteFirstTeams(organizer: Organizer; display: Display; division: CompetitionId) =
  ## The best go up, but no reserve teams.
  let table = organizer.tableOf(division)
  var left = table.goUp
  for i, line in table.lines:
    if left == 0: break
    if organizer.game.clubs[line.club].isReserveTeam: continue
    let spot = Spot(competition: division, line: i)
    organizer.winPromotion(display, spot, organizer.lineOf(spot).fate)
    dec left

proc relegateWithReserves(organizer: Organizer; display: Display;
                          first, second: CompetitionId) =
  ## The last go down. If their reserve teams play where they come, these have to make room.
  let table = organizer.tableOf(first)
  for i in 1 .. table.goDown:
    let spot = Spot(competition: first, line: table.lines.len - i)
    let line = organizer.lineOf(spot)
    let reserves = organizer.game.clubs[line.club].reserves
    organizer.relegate(display, spot, line.fate)
    if reserves.isNone: continue
    let below = organizer.findClub(second, reserves.get)
    if below.isSome: organizer.relegate(display, below.get, organizer.lineOf(below.get).fate)

proc missPromotion(organizer: Organizer; division: CompetitionId) =
  ## No club can go up any more. Reserve teams never could, so nobody hoped for it there.
  if forgottenClauses in organizer.kept: return
  for i, line in organizer.tableOf(division).lines:
    if not organizer.game.clubs[line.club].isReserveTeam:
      organizer.missPromotion(Spot(competition: division, line: i), line.fate)

proc losePlayoffs(organizer: Organizer; division: CompetitionId) =
  ## The playoffs are over, and whoever has won them has gone up.
  for i, line in organizer.tableOf(division).lines:
    if line.fate == inPlayoffs: organizer.losePlayoffs(Spot(competition: division, line: i))

proc finishSpain*(organizer: Organizer; display: Display) =
  let (first, second) = (organizer.division(spanishFirst), organizer.division(spanishSecond))
  organizer.promoteFirstTeams(display, second)
  organizer.missPromotion(second)
  organizer.relegateWithReserves(display, first, second)
  for division in [first, second]: organizer.setNothingNew(division)
  for division in [first, second]: organizer.close(division)

proc settleRest(organizer: Organizer; display: Display; division: CompetitionId) =
  ## Who has missed promotion, and who goes down.
  let table = organizer.tableOf(division)
  for verdict in table.judgeBottom(cannotGoUp, table.goUp) &
      table.judgeBottom(goesDownNow, table.lines.len - table.goDown):
    let spot = Spot(competition: division, line: verdict.line)
    let fate = organizer.lineOf(spot).fate
    if verdict.kind == cannotGoUp: organizer.missPromotion(spot, fate)
    else: organizer.relegate(display, spot, fate)
  organizer.setNothingNew(division)
  organizer.close(division)

proc promoteWinner(organizer: Organizer; display: Display; division: CompetitionId;
                   winner: ClubId) =
  ## A club has won the playoffs.
  let spot = organizer.findClub(division, winner)
  if spot.isSome: organizer.winPromotion(display, spot.get, organizer.lineOf(spot.get).fate)

proc finishNetherlands*(organizer: Organizer; display: Display) =
  ## Two clubs of the first division and six of the second play in groups, whose winners are in the
  ## first division then.
  const firstDivisionClubs = 2
  let (first, second) = (organizer.division(dutchFirst), organizer.division(dutchSecond))
  let playoffs = organizer.division(dutchPlayoffs)
  organizer.settleRest(display, second)
  let defenders = organizer.entrantsOf(playoffs)[0 ..< firstDivisionClubs]
  var winners: seq[ClubId]
  for group in 0 ..< organizer.game.competitions[playoffs].groups:
    winners.add organizer.tableOf(playoffs, group).lines[0].club
  for winner in winners:
    if winner notin defenders: organizer.promoteWinner(display, second, winner)
  organizer.losePlayoffs(second)
  for i, defender in defenders:
    if defender in winners: continue
    let table = organizer.tableOf(first)
    let line = table.lines.len - table.goDown - firstDivisionClubs + i
    organizer.relegate(display, Spot(competition: first, line: line), table.lines[line].fate)

proc finishBelgium*(organizer: Organizer; display: Display) =
  organizer.close(organizer.division(belgianFirst))
  organizer.settleRest(display, organizer.division(belgianSecond))
  organizer.promoteWinner(display, organizer.division(belgianSecond),
                          organizer.tableOf(organizer.division(belgianPlayoffs)).lines[0].club)
  organizer.losePlayoffs(organizer.division(belgianSecond))
