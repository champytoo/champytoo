## What some leagues only settle on the last day of the season: in Spain, where reserve teams play
## with the others, and in the Netherlands and Belgium after their playoffs.

import std/options
import ../sim/league_verdicts
import ../ui/display
import competition_office, league_days, season_outcomes

template division(office: CompetitionOffice; name: FamousCompetition): CompetitionId =
  office.game.famous[name]

proc findClub(office: CompetitionOffice; division: CompetitionId; club: ClubId): Option[Spot] =
  ## Where a club is in the table of a division.
  for i, line in office.tableOf(division).lines:
    if line.club == club: return some(Spot(competition: division, line: i))
  none(Spot)

proc promoteFirstTeams(office: CompetitionOffice; display: Display; division: CompetitionId) =
  ## The best go up, but no reserve teams.
  let table = office.tableOf(division)
  var left = table.goUp
  for i, line in table.lines:
    if left == 0: break
    if office.game.clubs[line.club].isReserveTeam: continue
    let spot = Spot(competition: division, line: i)
    office.winPromotion(display, spot, office.lineOf(spot).fate)
    dec left

proc relegateWithReserves(office: CompetitionOffice; display: Display;
                          first, second: CompetitionId) =
  ## The last go down. If their reserve teams play where they come, these have to make room.
  let table = office.tableOf(first)
  for i in 1 .. table.goDown:
    let spot = Spot(competition: first, line: table.lines.len - i)
    let line = office.lineOf(spot)
    let reserves = office.game.clubs[line.club].reserves
    office.relegate(display, spot, line.fate)
    if reserves.isNone: continue
    let below = office.findClub(second, reserves.get)
    if below.isSome: office.relegate(display, below.get, office.lineOf(below.get).fate)

proc missPromotion(office: CompetitionOffice; division: CompetitionId) =
  ## No club can go up any more. Reserve teams never could, so nobody hoped for it there.
  if forgottenClauses in office.kept: return
  for i, line in office.tableOf(division).lines:
    if not office.game.clubs[line.club].isReserveTeam:
      office.missPromotion(Spot(competition: division, line: i), line.fate)

proc losePlayoffs(office: CompetitionOffice; division: CompetitionId) =
  ## The playoffs are over, and whoever has won them has gone up.
  for i, line in office.tableOf(division).lines:
    if line.fate == inPlayoffs: office.losePlayoffs(Spot(competition: division, line: i))

proc finishSpain*(office: CompetitionOffice; display: Display) =
  let (first, second) = (office.division(spanishFirst), office.division(spanishSecond))
  office.promoteFirstTeams(display, second)
  office.missPromotion(second)
  office.relegateWithReserves(display, first, second)
  for division in [first, second]: office.setNothingNew(division)
  for division in [first, second]: office.close(division)

proc settleRest(office: CompetitionOffice; display: Display; division: CompetitionId) =
  ## Who has missed promotion, and who goes down.
  let table = office.tableOf(division)
  for verdict in table.judgeBottom(cannotGoUp, table.goUp) &
      table.judgeBottom(goesDownNow, table.lines.len - table.goDown):
    let spot = Spot(competition: division, line: verdict.line)
    let fate = office.lineOf(spot).fate
    if verdict.kind == cannotGoUp: office.missPromotion(spot, fate)
    else: office.relegate(display, spot, fate)
  office.setNothingNew(division)
  office.close(division)

proc promoteWinner(office: CompetitionOffice; display: Display; division: CompetitionId;
                   winner: ClubId) =
  ## A club has won the playoffs.
  let spot = office.findClub(division, winner)
  if spot.isSome: office.winPromotion(display, spot.get, office.lineOf(spot.get).fate)

proc finishNetherlands*(office: CompetitionOffice; display: Display) =
  ## Two clubs of the first division and six of the second play in groups, whose winners are in the
  ## first division then.
  const firstDivisionClubs = 2
  let (first, second) = (office.division(dutchFirst), office.division(dutchSecond))
  let playoffs = office.division(dutchPlayoffs)
  office.settleRest(display, second)
  let defenders = office.entrantsOf(playoffs)[0 ..< firstDivisionClubs]
  var winners: seq[ClubId]
  for group in 0 ..< office.game.competitions[playoffs].groups:
    winners.add office.tableOf(playoffs, group).lines[0].club
  for winner in winners:
    if winner notin defenders: office.promoteWinner(display, second, winner)
  office.losePlayoffs(second)
  for i, defender in defenders:
    if defender in winners: continue
    let table = office.tableOf(first)
    let line = table.lines.len - table.goDown - firstDivisionClubs + i
    office.relegate(display, Spot(competition: first, line: line), table.lines[line].fate)

proc finishBelgium*(office: CompetitionOffice; display: Display) =
  office.close(office.division(belgianFirst))
  office.settleRest(display, office.division(belgianSecond))
  office.promoteWinner(display, office.division(belgianSecond),
                       office.tableOf(office.division(belgianPlayoffs)).lines[0].club)
  office.losePlayoffs(office.division(belgianSecond))
