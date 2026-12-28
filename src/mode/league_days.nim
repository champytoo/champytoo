## What the matches of a day change in the leagues: the tables, what the boards think of them, and
## what has become certain.

import std/options
import ../sim/[league_plans, league_positions, league_verdicts, mutual_points, season_outcomes,
    season_days, teams]
import ../ui/[display, table_news]
import competition_office, fixture_office, season_outcomes

proc tellAboutPosition(office: CompetitionOffice; display: Display; club: ClubId; verdict: int) =
  ## Let the board say what it thinks of the place in the league to a person who leads the club.
  let text = verdict.describePosition
  if text.isSome and office.game.isLedByHuman(club):
    display.tell(Message(team: club, title: boardMessage, text: text.get))

proc notePlace(office: CompetitionOffice; display: Display; spot: Spot; table: LeagueTable) =
  ## Remember where a club is in its league, and let its board think about it.
  const fewestMatches = 2 ## to judge a club by
  let (line, place) = (table.lines[spot.line], spot.line + 1)
  office.refresh(line.club)
  template club: untyped = office.game.clubs[line.club]
  club.newest = LeaguePlace(season: office.game.season, division: spot.competition, place: place)
  if line.played >= fewestMatches:
    let verdict = table.judgePosition(place, office.readExpectedPlace(line.club, spot.competition))
    club.rememberVerdict(verdict, table, line.played)
    office.store(line.club)
    if club.isTimeToComment(table, line.played):
      office.tellAboutPosition(display, line.club, verdict)
  if table.isOver: (club.lastDivision, club.lastPosition) = (some(spot.competition), place)
  office.store(line.club)

proc orderTables*(office: CompetitionOffice; display: Display) =
  ## Put all tables in order in which something has changed.
  for id in office.game.competitions.ids:
    for group in 0 ..< office.game.competitions[id].groups:
      var table = office.readTable(id, group)
      if table.news != newResults: continue
      table.order(office.game.competitions[id].countsDifference)
      table.news = newOrder
      for i, line in table.lines.mpairs: line.positions[line.played] = i + 1
      office.storeTable(id, group, table)
      if office.game.competitions[id].kind != league: continue
      for i in 0 ..< table.lines.len:
        office.notePlace(display, Spot(competition: id, group: group, line: i), table)

proc carryOut(office: CompetitionOffice; display: Display; division: CompetitionId;
              verdict: Verdict) =
  ## Let something be certain from now on.
  let spot = Spot(competition: division, line: verdict.line)
  let fate = office.readTable(division).lines[verdict.line].fate
  case verdict.kind
  of winsTitle: office.winLeague(display, spot, fate)
  of winsPromotion: office.winPromotion(display, spot, fate)
  of reachesPlayoffs: office.reachPlayoffs(display, spot, fate)
  of cannotGoUp: office.missPromotion(spot, fate)
  of hasToPlayToStay: office.keepForPlayoffs(spot, fate, spared = {inPlayoffs, goesDown})
  of goesDownNow: office.relegate(display, spot, fate)

proc payForPlaces*(office: CompetitionOffice; division: CompetitionId; isShared = false) =
  ## Give every club its share for the season. If two still play for the title, both are first.
  let table = office.readTable(division)
  let (standard, extra) = (office.game.competitions[division].standard,
                           office.game.competitions[division].placeMoney)
  const mostPoints = 5000 ## for a manager, times the standard of the league
  for i, line in table.lines:
    let place = if isShared and i == 1: 0 else: i
    let behind = table.lines.len - place
    let team = table.lines[place].club
    let amount = office.game.moneyFor(division) + float(behind) * extra
    if amount != 0: office.payForPlace(team, amount, division, place + 1)
    office.refresh(team)
    office.game.praiseManager(team, standard * mostPoints * behind div table.lines.len)
    office.store(team)
    let (stand, sum) = (table.lines[place], table.lines[place].total)
    office.noteInCareer(team, finishedLeague, @[int(division), place + 1, stand.played, sum.won,
                                                sum.drawn, sum.lost, sum.scored, sum.conceded,
                                                stand.points])

proc close*(office: CompetitionOffice; division: CompetitionId) =
  ## Write a season into the history of a league, and pay everybody.
  let table = office.readTable(division)
  office.keepHistory(division, table.lines[0].club, table.lines[1].club)
  office.payForPlaces(division)

proc findMatches(office: CompetitionOffice; division: CompetitionId): seq[Fixture] =
  ## All matches of a season in a league.
  var date = seasonStart.dateIn(office.game.season)
  let next = seasonStart.dateIn(office.game.season + 1)
  result = @[]
  while date < next:
    for fixture in office.fixtures.fixturesOn(date, none(ClubId)):
      if fixture.competition == division: result.add fixture
    date = date.dayAfter

proc settleTie(office: CompetitionOffice; display: Display; division: CompetitionId) =
  ## Some clubs have the same points, and one of them has to go down: the matches between them
  ## count, and if that does not help either then two have to play for it.
  var table = office.readTable(division)
  let border = table.lines.len - table.goDown
  if not table.hasSamePoints(border - 1, border): return
  let tied = table.compareTied(border, office.findMatches(division))
  office.storeTable(division, 0, table)
  if table.lines[border - 1].mutualPoints == table.lines[border].mutualPoints:
    for line in [border - 1, border]:
      office.keepForPlayoffs(Spot(competition: division, line: line), table.lines[line].fate,
                             spared = {inPlayoffs, goesDown})
  for line in border .. tied.b:
    let fate = office.readTable(division).lines[line].fate
    if fate == undecidedYet:
      office.relegate(display, Spot(competition: division, line: line), fate)

proc finish(office: CompetitionOffice; plan: LeaguePlan; division: CompetitionId) =
  ## Finish a season. In some leagues the first two may still have to play for the title.
  let table = office.readTable(division)
  if plan.titleRule == byDifference or not table.hasSamePoints(0, 1): office.close(division)
  else:
    for line in 0 .. 1:
      office.keepForPlayoffs(Spot(competition: division, line: line), table.lines[line].fate,
                             spared = {champion, goesUp, inPlayoffs})
    office.payForPlaces(division, isShared = true)

proc setNothingNew*(office: CompetitionOffice; competition: CompetitionId; group = 0) =
  ## There is no more to settle in a table for now.
  var table = office.readTable(competition, group)
  table.news = nothingNew
  office.storeTable(competition, group, table)

proc settleLeague*(office: CompetitionOffice; display: Display; plan: LeaguePlan) =
  ## Look at a league after its matches.
  let division = office.game.famous[plan.division]
  let table = office.readTable(division)
  if table.news != newOrder: return
  office.refresh(table.lines[0].club)
  let verdicts = table.judge(plan, office.game.clubs[table.lines[0].club].isReserveTeam)
  for verdict in verdicts:
    if verdict.kind != goesDownNow: office.carryOut(display, division, verdict)
  if plan.division == italianFirst and table.isOver:
    office.finish(plan, division)
    office.settleTie(display, division)
  for verdict in verdicts:
    if verdict.kind == goesDownNow: office.carryOut(display, division, verdict)
  if relegations notin plan.leftForLater: office.setNothingNew(division)
  if plan.division != italianFirst and table.isOver and closing notin plan.leftForLater:
    office.finish(plan, division)
