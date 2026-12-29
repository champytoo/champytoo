## What the matches of a day change in the leagues, and what some only settle on the last day.

import std/options
import ../../sim/[calendar, teams]
import ../../sim/clubs/finances
import ../../sim/competitions/[league_plans, outcomes, standings]
import ../../sim/managers/boards
import ../../ui/[competition_news, display]
import ../matches/arranging
import organizer, season_outcomes

# --- League days ---
# What the matches of a day change in the leagues: the tables, what the boards think of them, and
# what has become certain.

proc tellAboutPosition(organizer: Organizer; display: Display; club: ClubId; verdict: int) =
  ## Let the board say what it thinks of the place in the league to a person who leads the club.
  let text = verdict.describePosition
  if text.isSome and organizer.game.isLedByHuman(club):
    display.tell(Message(team: club, title: organizer.game.titleOfVerdict(club), text: text.get))

proc notePlace(organizer: Organizer; display: Display; spot: Spot; table: LeagueTable) =
  ## Remember where a club is in its league, and let its board think about it.
  const fewestMatches = 2 ## to judge a club by
  let (line, place) = (table.lines[spot.line], spot.line + 1)
  template club: untyped = organizer.game.clubs[line.club]
  club.newest = LeaguePlace(season: organizer.game.season, division: spot.competition, place: place)
  if line.played >= fewestMatches:
    let verdict = table.judgePosition(place, organizer.expectedPlaceOf(line.club, spot.competition))
    club.rememberVerdict(verdict, table, line.played)
    if club.isTimeToComment(table, line.played):
      organizer.tellAboutPosition(display, line.club, verdict)
  if table.isOver: (club.lastDivision, club.lastPosition) = (some(spot.competition), place)

proc orderTables*(organizer: Organizer; display: Display) =
  ## Put all tables in order in which something has changed.
  for id in organizer.game.competitions.ids:
    for group in 0 ..< organizer.game.competitions[id].groups:
      template table: untyped = organizer.tableOf(id, group)
      if table.news != newResults: continue
      table.order(organizer.game.competitions[id].countsDifference)
      table.news = newOrder
      for i, line in table.lines.mpairs: line.positions[line.played] = i + 1
      if organizer.game.competitions[id].kind != league: continue
      let ordered = table
      for i in 0 ..< ordered.lines.len:
        organizer.notePlace(display, Spot(competition: id, group: group, line: i), ordered)

proc carryOut(organizer: Organizer; display: Display; division: CompetitionId;
              verdict: Verdict) =
  ## Let something be certain from now on.
  let spot = Spot(competition: division, line: verdict.line)
  let fate = organizer.tableOf(division).lines[verdict.line].fate
  case verdict.kind
  of winsTitle: organizer.winLeague(display, spot, fate)
  of winsPromotion: organizer.winPromotion(display, spot, fate)
  of reachesPlayoffs: organizer.reachPlayoffs(display, spot, fate)
  of cannotGoUp: organizer.missPromotion(spot, fate)
  of hasToPlayToStay: organizer.keepForPlayoffs(spot, fate, spared = {inPlayoffs, goesDown})
  of goesDownNow: organizer.relegate(display, spot, fate)

proc payForPlaces*(organizer: Organizer; division: CompetitionId; isShared = false) =
  ## Give every club its share for the season. If two still play for the title, both are first.
  ## With `unevenSharedTitle` one of them gets what both have earned.
  let table = organizer.tableOf(division)
  let (standard, extra) = (organizer.game.competitions[division].standard,
                           organizer.game.competitions[division].placeMoney)
  const mostPoints = 5000 ## for a manager, times the standard of the league
  for i, line in table.lines:
    let place = if isShared and i == 1: 0 else: i
    let behind = table.lines.len - place
    let stand = if unevenSharedTitle in organizer.kept: table.lines[place] else: line
    let (team, sum) = (stand.club, stand.total)
    let amount = organizer.game.moneyFor(division, organizer.kept) + float(behind) * extra
    if amount != 0: organizer.doors.payForPlace(team, amount, division, place + 1)
    organizer.game.praiseManager(team, standard * mostPoints * behind div table.lines.len)
    organizer.noteInCareer(team, finishedLeague, @[int(division), place + 1, stand.played, sum.won,
                                                   sum.drawn, sum.lost, sum.scored, sum.conceded,
                                                   stand.points])

proc close*(organizer: Organizer; division: CompetitionId) =
  ## Write a season into the history of a league, and pay everybody.
  let table = organizer.tableOf(division)
  organizer.keepHistory(division, table.lines[0].club, table.lines[1].club)
  organizer.payForPlaces(division)

proc findMatches(organizer: Organizer; division: CompetitionId): seq[Fixture] =
  ## All matches of a season in a league.
  var date = seasonStart.dateIn(organizer.game.season)
  let next = seasonStart.dateIn(organizer.game.season + 1)
  result = @[]
  while date < next:
    for fixture in organizer.planner.fixturesOn(date, none(ClubId)):
      if fixture.competition == division: result.add fixture
    date = date.dayAfter

proc settleTie(organizer: Organizer; display: Display; division: CompetitionId) =
  ## Some clubs have the same points, and one of them has to go down: the matches between them
  ## count, and if that does not help either then two have to play for it.
  template table: untyped = organizer.tableOf(division)
  let border = table.lines.len - table.goDown
  if not table.hasSamePoints(border - 1, border): return
  let tied = table.compareTied(border, organizer.findMatches(division))
  if table.lines[border - 1].mutualPoints == table.lines[border].mutualPoints:
    for line in [border - 1, border]:
      organizer.keepForPlayoffs(Spot(competition: division, line: line), table.lines[line].fate,
                                spared = {inPlayoffs, goesDown})
  for line in border .. tied.b:
    let fate = organizer.tableOf(division).lines[line].fate
    if fate == undecidedYet:
      organizer.relegate(display, Spot(competition: division, line: line), fate)

proc finish(organizer: Organizer; plan: LeaguePlan; division: CompetitionId) =
  ## Finish a season. In some leagues the first two may still have to play for the title.
  let table = organizer.tableOf(division)
  if plan.titleRule == byDifference or not table.hasSamePoints(0, 1): organizer.close(division)
  else:
    for line in 0 .. 1:
      organizer.keepForPlayoffs(Spot(competition: division, line: line), table.lines[line].fate,
                                spared = {champion, goesUp, inPlayoffs})
    organizer.payForPlaces(division, isShared = true)

proc setNothingNew*(organizer: Organizer; competition: CompetitionId; group = 0) =
  ## There is no more to settle in a table for now.
  organizer.tableOf(competition, group).news = nothingNew

proc settleLeague*(organizer: Organizer; display: Display; plan: LeaguePlan) =
  ## Look at a league after its matches.
  let division = organizer.game.famous[plan.division]
  let table = organizer.tableOf(division)
  if table.news != newOrder: return
  let verdicts = table.judge(plan, organizer.game.clubs[table.lines[0].club].isReserveTeam)
  for verdict in verdicts:
    if verdict.kind != goesDownNow: organizer.carryOut(display, division, verdict)
  if plan.division == italianFirst and table.isOver:
    organizer.finish(plan, division)
    organizer.settleTie(display, division)
  for verdict in verdicts:
    if verdict.kind == goesDownNow: organizer.carryOut(display, division, verdict)
  if relegations notin plan.leftForLater: organizer.setNothingNew(division)
  if plan.division != italianFirst and table.isOver and closing notin plan.leftForLater:
    organizer.finish(plan, division)

# --- League ends ---
# What some leagues only settle on the last day of the season: in Spain, where reserve teams play
# with the others, and in the Netherlands and Belgium after their playoffs.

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
