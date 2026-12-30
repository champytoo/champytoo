## Groups in cups and playoffs: the draw, the matches, and who goes on.

import std/[options, sequtils]
import ../../sim/competitions/[cup_draws, cup_plans, group_stages, standings, tables]
import ../../ui/[competition_news, display]
import ../matches/arranging
import league_days, league_season, organizer, season_outcomes

proc setGroupCount*(organizer: Organizer; cup: CompetitionId; groups: int) =
  ## Give a competition so many groups. In a game from 95/96 or 96/97 it can have too few: the
  ## Champions League had only four then, and the qualifiers had eight in 95/96.
  organizer.game.competitions[cup].groups = groups
  organizer.campaign(cup).tables.setLen(groups)
  for table in organizer.campaign(cup).tables.mitems:
    table.pointsPerWin = organizer.game.competitions[cup].pointsPerWin

proc prepareGroups*(organizer: Organizer; cup: CompetitionId; plan: GroupPlan) =
  ## Set how many teams each group has, and how many of them go on.
  for group in 0 ..< organizer.game.competitions[cup].groups:
    template table: untyped = organizer.tableOf(cup, group)
    table.lines.setLen(plan.size)
    (table.matches, table.goUp) = (plan.matches, plan.through)

proc drawGroup(organizer: Organizer; cup: CompetitionId; group: int; plan: GroupPlan;
               drawn: var seq[ClubId]) =
  ## Fill a group with teams out of pots.
  let groups = organizer.game.competitions[cup].groups
  let teams = organizer.contendersOf(cup).mapIt(it.team.get)
  let seeds = organizer.campaign(cup).seeds
  let entrants = organizer.entrantsOf(cup)
  let half = if group < groups div 2: 0 ..< entrants.len div 2
             else: entrants.len div 2 .. entrants.high
  template table: untyped = organizer.tableOf(cup, group)
  for i, line in table.lines.mpairs:
    let pot = case plan.draw
      of anywhere: entrants
      of byHalves: entrants[half]
      of seedsApart, byStrength:
        teams.findPot(drawn, seeds, plan.levelAt(group, i, groups, seeds.len))
    line.club = teams.drawOne(drawn, organizer.random, pot)

proc arrangeMatches(organizer: Organizer; cup: CompetitionId; group: int;
                    matches: seq[GroupMatch]) =
  let lines = organizer.tableOf(cup, group).lines
  for match in matches:
    organizer.planner.arrange(Arrangement(
      start: organizer.game.competitions[cup].rounds[match.round].date.get,
      proposal: Proposal(competition: cup, round: match.round,
                         teams: [lines[match.lines[homeSide]].club,
                                 lines[match.lines[awaySide]].club])))

proc tellGroups*(organizer: Organizer; cup: CompetitionId) =
  ## Put the teams in the order of the alphabet, and tell people who else is in their groups.
  let groups = organizer.game.competitions[cup].groups
  for group in 0 ..< groups: organizer.orderByName(cup, group)
  for group in 0 ..< groups:
    let teams = organizer.tableOf(cup, group).lines.mapIt(it.club)
    if organizer.game.isGroupNews(cup, teams):
      organizer.display.tell(organizer.game.tellAboutGroup(cup, group, teams))

proc fillGroups*(organizer: Organizer; cup: CompetitionId; plan: GroupPlan) =
  ## Draw all groups.
  var drawn: seq[ClubId]
  for group in 0 ..< organizer.game.competitions[cup].groups:
    organizer.drawGroup(cup, group, plan, drawn)

proc drawGroups*(organizer: Organizer; cup: CompetitionId; plan: GroupPlan) =
  ## Draw all groups, arrange their matches, and tell the people whose teams are in them.
  let groups = organizer.game.competitions[cup].groups
  let matches = plan.listGroupMatches
  if plan.draw == byHalves:
    organizer.fillGroups(cup, plan)
    for round in 0 .. matches[^1].round:
      for group in 0 ..< groups:
        organizer.arrangeMatches(cup, group, matches.filterIt(it.round == round))
  else:
    var drawn: seq[ClubId]
    for group in 0 ..< groups:
      organizer.drawGroup(cup, group, plan, drawn)
      organizer.arrangeMatches(cup, group, matches)
  organizer.tellGroups(cup)

proc settleSeconds(organizer: Organizer; cup: CompetitionId; plan: GroupPlan) =
  ## When all matches in the groups are played, decide about the teams in second place.
  const second = 1
  let groups = organizer.game.competitions[cup].groups
  let tables = toSeq(0 ..< groups).mapIt(organizer.tableOf(cup, it))
  if not tables.allIt(it.isOver): return
  let chosen = tables.mapIt(it.lines[second]).findExtremes(
    plan, organizer.game.competitions[cup].countsDifference)
  let places = plan.countPlaces(groups, isForFirst = false)
  for group, table in tables:
    let spot = Spot(competition: cup, group: group, line: second)
    let isChosen = group in chosen
    case plan.seconds
    of likeFirst: discard
    of bestGoOn, worstGoOut:
      if isChosen == (plan.seconds == bestGoOn): organizer.comeThrough(spot, places)
      else: organizer.goOut(spot, places)
    of bestGoesOn:
      if isChosen: organizer.comeThrough(spot, places)
      else: organizer.keepForPlayoffs(spot, spared = {champion, goesUp, inPlayoffs})

proc judgeGroups*(organizer: Organizer; cup: CompetitionId; plan: GroupPlan; forgetsLast = false) =
  ## After matches, tell who is certain to go on or to be out. The original forgets that it has
  ## looked at the last group of one cup, and so looks at all of them again, which changes nothing.
  let groups = organizer.game.competitions[cup].groups
  if not (0 ..< groups).anyIt(organizer.tableOf(cup, it).news == newOrder): return
  for group in 0 ..< groups:
    let table = organizer.tableOf(cup, group)
    for verdict in table.judgeGroup(plan):
      let spot = Spot(competition: cup, group: group, line: verdict.line)
      if verdict.kind == cannotGoUp:
        organizer.goOut(spot, plan.countPlaces(groups, isForFirst = false))
      else: organizer.comeThrough(spot, plan.countPlaces(groups, isForFirst = true))
  if plan.seconds != likeFirst: organizer.settleSeconds(cup, plan)
  for group in 0 ..< (if forgetsLast: groups - 1 else: groups): organizer.setNothingNew(cup, group)

proc listThrough*(organizer: Organizer; cup: CompetitionId;
                  order: seq[GroupSeat]): seq[ClubId] =
  ## The teams that have come through their groups, in a planned order or as they are in the tables.
  result = @[]
  if order.len > 0:
    for seat in order:
      let line = organizer.tableOf(cup, seat.group).lines[seat.line]
      if line.fate == goesUp: result.add line.club
    return
  for group in 0 ..< organizer.game.competitions[cup].groups:
    let table = organizer.tableOf(cup, group)
    for line in 0 ..< table.goUp: result.add table.lines[line].club
