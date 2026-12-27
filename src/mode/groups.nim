## Groups in cups and playoffs: the draw, the matches, and who goes on.

import std/sequtils
import ../sim/[cup_plans, draws, group_stages, league_verdicts, tables]
import ../ui/display
import arranging, competition_office, fixture_office, league_days, league_season,
    season_outcomes

proc prepareGroups*(office: CompetitionOffice; cup: CompetitionId; plan: GroupPlan) =
  ## Set how many teams each group has, and how many of them go on.
  for group in 0 ..< office.game.competitions[cup].groups:
    var table = office.readTable(cup, group)
    table.lines.setLen(plan.size)
    (table.matches, table.goUp) = (plan.matches, plan.through)
    office.storeTable(cup, group, table)

proc drawGroup(office: CompetitionOffice; cup: CompetitionId; group: int; pot: seq[ClubId];
               drawn: var seq[ClubId]) =
  ## Fill a group with teams out of a pot.
  let teams = office.readContenders(cup).mapIt(it.team.get)
  var random = office.readRandom
  var table = office.readTable(cup, group)
  for line in table.lines.mitems: line.club = teams.drawOne(drawn, random, pot)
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

proc drawGroups*(office: CompetitionOffice; display: Display; cup: CompetitionId;
                 plan: GroupPlan) =
  ## Draw all groups, arrange their matches, and tell the people whose teams are in them.
  let groups = office.game.competitions[cup].groups
  let entrants = office.readEntrants(cup)
  let matches = plan.listGroupMatches
  var drawn: seq[ClubId]
  if plan.isRegional:
    let half = entrants.len div 2
    for group in 0 ..< groups:
      let pot = if group < groups div 2: entrants[0 ..< half] else: entrants[half .. ^1]
      office.drawGroup(cup, group, pot, drawn)
    for round in 0 .. matches[^1].round:
      for group in 0 ..< groups:
        office.arrangeMatches(display, cup, group, matches.filterIt(it.round == round))
  else:
    for group in 0 ..< groups:
      office.drawGroup(cup, group, entrants, drawn)
      office.arrangeMatches(display, cup, group, matches)
  for group in 0 ..< groups: office.orderByName(cup, group)
  office.announceGroups(cup)

proc judgeGroups*(office: CompetitionOffice; display: Display; cup: CompetitionId;
                  forgetsLast: bool) =
  ## After matches, tell who is certain to go on or to be out. The original forgets that it has
  ## looked at the last group of one cup, and so looks at all of them again, which changes nothing.
  let groups = office.game.competitions[cup].groups
  if not (0 ..< groups).anyIt(office.readTable(cup, it).news == newOrder): return
  for group in 0 ..< groups:
    let table = office.readTable(cup, group)
    let places = groups * table.goUp
    for verdict in table.judgeGroup:
      let spot = Spot(competition: cup, group: group, line: verdict.line)
      let fate = office.readTable(cup, group).lines[verdict.line].fate
      if verdict.kind == cannotGoUp: office.goOut(display, spot, fate, places)
      else: office.comeThrough(display, spot, fate, places)
  for group in 0 ..< (if forgetsLast: groups - 1 else: groups): office.setNothingNew(cup, group)

proc listThrough*(office: CompetitionOffice; cup: CompetitionId): seq[ClubId] =
  ## The best teams of all groups.
  for group in 0 ..< office.game.competitions[cup].groups:
    let table = office.readTable(cup, group)
    for line in 0 ..< table.goUp: result.add table.lines[line].club
