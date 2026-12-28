## Groups in cups and playoffs: the draw, the matches, and who goes on.

import std/[options, sequtils]
import ../sim/[cup_plans, draws, group_stages, league_verdicts, tables]
import ../ui/[display, draw_news]
import arranging, competition_office, fixture_office, league_days, league_season,
    season_outcomes

proc prepareGroups*(office: CompetitionOffice; cup: CompetitionId; plan: GroupPlan) =
  ## Set how many teams each group has, and how many of them go on.
  for group in 0 ..< office.game.competitions[cup].groups:
    var table = office.readTable(cup, group)
    table.lines.setLen(plan.size)
    (table.matches, table.goUp) = (plan.matches, plan.through)
    office.storeTable(cup, group, table)

proc drawGroup(office: CompetitionOffice; cup: CompetitionId; group: int; plan: GroupPlan;
               drawn: var seq[ClubId]) =
  ## Fill a group with teams out of pots.
  let groups = office.game.competitions[cup].groups
  let teams = office.readContenders(cup).mapIt(it.team.get)
  let seeds = office.readSeeds(cup)
  let entrants = office.readEntrants(cup)
  let half = if group < groups div 2: 0 ..< entrants.len div 2
             else: entrants.len div 2 .. entrants.high
  var random = office.readRandom
  var table = office.readTable(cup, group)
  for i, line in table.lines.mpairs:
    let pot = case plan.draw
      of anywhere: entrants
      of byHalves: entrants[half]
      of seedsApart, byStrength:
        teams.findPot(drawn, seeds, plan.levelAt(group, i, groups, seeds.len))
    line.club = teams.drawOne(drawn, random, pot)
  office.storeTable(cup, group, table)
  office.storeRandom(random)

proc arrangeMatches(office: CompetitionOffice; display: Display; cup: CompetitionId; group: int;
                    matches: seq[GroupMatch]) =
  let table = office.readTable(cup, group)
  for match in matches:
    office.fixtures.arrange(display, Arrangement(
      start: office.game.competitions[cup].rounds[match.round].date.get,
      proposal: Proposal(competition: cup, round: match.round,
                         teams: [table.lines[match.lines[homeSide]].club,
                                 table.lines[match.lines[awaySide]].club])))

proc tellGroups*(office: CompetitionOffice; display: Display; cup: CompetitionId) =
  ## Put the teams in the order of the alphabet, and tell people who else is in their groups.
  let groups = office.game.competitions[cup].groups
  for group in 0 ..< groups: office.orderByName(cup, group)
  for group in 0 ..< groups:
    let teams = office.readTable(cup, group).lines.mapIt(it.club)
    for team in teams:
      office.refresh(team)
      let nation = office.game.clubs[team].nation
      if nation.isSome: office.refresh(nation.get)
    if office.game.isGroupNews(cup, teams):
      display.tell(office.game.tellAboutGroup(cup, group, teams))

proc fillGroups*(office: CompetitionOffice; cup: CompetitionId; plan: GroupPlan) =
  ## Draw all groups.
  var drawn: seq[ClubId]
  for group in 0 ..< office.game.competitions[cup].groups: office.drawGroup(cup, group, plan, drawn)

proc drawGroups*(office: CompetitionOffice; display: Display; cup: CompetitionId;
                 plan: GroupPlan) =
  ## Draw all groups, arrange their matches, and tell the people whose teams are in them.
  let groups = office.game.competitions[cup].groups
  let matches = plan.listGroupMatches
  if plan.draw == byHalves:
    office.fillGroups(cup, plan)
    for round in 0 .. matches[^1].round:
      for group in 0 ..< groups:
        office.arrangeMatches(display, cup, group, matches.filterIt(it.round == round))
  else:
    var drawn: seq[ClubId]
    for group in 0 ..< groups:
      office.drawGroup(cup, group, plan, drawn)
      office.arrangeMatches(display, cup, group, matches)
  office.tellGroups(display, cup)

proc settleSeconds(office: CompetitionOffice; display: Display; cup: CompetitionId;
                   plan: GroupPlan) =
  ## When all matches in the groups are played, decide about the teams in second place.
  const second = 1
  let groups = office.game.competitions[cup].groups
  let tables = toSeq(0 ..< groups).mapIt(office.readTable(cup, it))
  if not tables.allIt(it.isOver): return
  let chosen = tables.mapIt(it.lines[second]).findExtremes(
    plan, office.game.competitions[cup].countsDifference)
  let places = plan.countPlaces(groups, isForFirst = false)
  for group, table in tables:
    let spot = Spot(competition: cup, group: group, line: second)
    let fate = table.lines[second].fate
    let isChosen = group in chosen
    case plan.seconds
    of likeFirst: discard
    of bestGoOn, worstGoOut:
      if isChosen == (plan.seconds == bestGoOn): office.comeThrough(display, spot, fate, places)
      else: office.goOut(display, spot, fate, places)
    of bestGoesOn:
      if isChosen: office.comeThrough(display, spot, fate, places)
      else: office.keepForPlayoffs(spot, fate, spared = {champion, goesUp, inPlayoffs})

proc judgeGroups*(office: CompetitionOffice; display: Display; cup: CompetitionId;
                  plan: GroupPlan; forgetsLast = false) =
  ## After matches, tell who is certain to go on or to be out. The original forgets that it has
  ## looked at the last group of one cup, and so looks at all of them again, which changes nothing.
  let groups = office.game.competitions[cup].groups
  if not (0 ..< groups).anyIt(office.readTable(cup, it).news == newOrder): return
  for group in 0 ..< groups:
    let table = office.readTable(cup, group)
    for verdict in table.judgeGroup(plan):
      let spot = Spot(competition: cup, group: group, line: verdict.line)
      let fate = office.readTable(cup, group).lines[verdict.line].fate
      if verdict.kind == cannotGoUp:
        office.goOut(display, spot, fate, plan.countPlaces(groups, isForFirst = false))
      else: office.comeThrough(display, spot, fate, plan.countPlaces(groups, isForFirst = true))
  if plan.seconds != likeFirst: office.settleSeconds(display, cup, plan)
  for group in 0 ..< (if forgetsLast: groups - 1 else: groups): office.setNothingNew(cup, group)

proc listThrough*(office: CompetitionOffice; cup: CompetitionId;
                  order: seq[GroupSeat]): seq[ClubId] =
  ## The teams that have come through their groups, in a planned order or as they are in the tables.
  result = @[]
  if order.len > 0:
    for seat in order:
      let line = office.readTable(cup, seat.group).lines[seat.line]
      if line.fate == goesUp: result.add line.club
    return
  for group in 0 ..< office.game.competitions[cup].groups:
    let table = office.readTable(cup, group)
    for line in 0 ..< table.goUp: result.add table.lines[line].club
