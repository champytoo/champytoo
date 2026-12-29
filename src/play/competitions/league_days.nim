## What the matches of a day change in the leagues: the tables, what the boards think of them, and
## what has become certain.

import std/options
import ../../sim/[season_days, teams]
import ../../sim/clubs/finances
import ../../sim/competitions/[league_plans, league_verdicts, mutual_points, season_outcomes]
import ../../sim/managers/league_positions
import ../../ui/[display, table_news]
import ../matches/match_planner
import organizer, season_outcomes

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
