## Groups in cups and playoffs: the draw, the matches, and who goes on.

import std/[options, sequtils]
import ../../sim/competitions/[cup_plans, draws, group_stages, league_verdicts, tables]
import ../../ui/[display, draw_news]
import ../matches/[arranging, match_planner]
import league_days, league_season, organizer, season_outcomes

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

proc arrangeMatches(organizer: Organizer; display: Display; cup: CompetitionId; group: int;
                    matches: seq[GroupMatch]) =
  let lines = organizer.tableOf(cup, group).lines
  for match in matches:
    organizer.planner.arrange(display, Arrangement(
      start: organizer.game.competitions[cup].rounds[match.round].date.get,
      proposal: Proposal(competition: cup, round: match.round,
                         teams: [lines[match.lines[homeSide]].club,
                                 lines[match.lines[awaySide]].club])))

proc tellGroups*(organizer: Organizer; display: Display; cup: CompetitionId) =
  ## Put the teams in the order of the alphabet, and tell people who else is in their groups.
  let groups = organizer.game.competitions[cup].groups
  for group in 0 ..< groups: organizer.orderByName(cup, group)
  for group in 0 ..< groups:
    let teams = organizer.tableOf(cup, group).lines.mapIt(it.club)
    if organizer.game.isGroupNews(cup, teams):
      display.tell(organizer.game.tellAboutGroup(cup, group, teams))

proc fillGroups*(organizer: Organizer; cup: CompetitionId; plan: GroupPlan) =
  ## Draw all groups.
  var drawn: seq[ClubId]
  for group in 0 ..< organizer.game.competitions[cup].groups:
    organizer.drawGroup(cup, group, plan, drawn)

proc drawGroups*(organizer: Organizer; display: Display; cup: CompetitionId;
                 plan: GroupPlan) =
  ## Draw all groups, arrange their matches, and tell the people whose teams are in them.
  let groups = organizer.game.competitions[cup].groups
  let matches = plan.listGroupMatches
  if plan.draw == byHalves:
    organizer.fillGroups(cup, plan)
    for round in 0 .. matches[^1].round:
      for group in 0 ..< groups:
        organizer.arrangeMatches(display, cup, group, matches.filterIt(it.round == round))
  else:
    var drawn: seq[ClubId]
    for group in 0 ..< groups:
      organizer.drawGroup(cup, group, plan, drawn)
      organizer.arrangeMatches(display, cup, group, matches)
  organizer.tellGroups(display, cup)

proc settleSeconds(organizer: Organizer; display: Display; cup: CompetitionId;
                   plan: GroupPlan) =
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
    let fate = table.lines[second].fate
    let isChosen = group in chosen
    case plan.seconds
    of likeFirst: discard
    of bestGoOn, worstGoOut:
      if isChosen == (plan.seconds == bestGoOn): organizer.comeThrough(display, spot, fate, places)
      else: organizer.goOut(display, spot, fate, places)
    of bestGoesOn:
      if isChosen: organizer.comeThrough(display, spot, fate, places)
      else: organizer.keepForPlayoffs(spot, fate, spared = {champion, goesUp, inPlayoffs})

proc judgeGroups*(organizer: Organizer; display: Display; cup: CompetitionId;
                  plan: GroupPlan; forgetsLast = false) =
  ## After matches, tell who is certain to go on or to be out. The original forgets that it has
  ## looked at the last group of one cup, and so looks at all of them again, which changes nothing.
  let groups = organizer.game.competitions[cup].groups
  if not (0 ..< groups).anyIt(organizer.tableOf(cup, it).news == newOrder): return
  for group in 0 ..< groups:
    let table = organizer.tableOf(cup, group)
    for verdict in table.judgeGroup(plan):
      let spot = Spot(competition: cup, group: group, line: verdict.line)
      let fate = organizer.tableOf(cup, group).lines[verdict.line].fate
      if verdict.kind == cannotGoUp:
        organizer.goOut(display, spot, fate, plan.countPlaces(groups, isForFirst = false))
      else: organizer.comeThrough(display, spot, fate, plan.countPlaces(groups, isForFirst = true))
  if plan.seconds != likeFirst: organizer.settleSeconds(display, cup, plan)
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
