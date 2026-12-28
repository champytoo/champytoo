## What the table of a league makes certain, however the matches that are left end.

import famous_competitions, league_plans, tables

type
  VerdictKind* = enum
    winsTitle, winsPromotion, reachesPlayoffs, cannotGoUp, hasToPlayToStay, goesDownNow
  Verdict* = object
    kind*: VerdictKind
    line*: int ## of the table, from 0
  Zones = object
    ## The parts of a table, by the lines that they begin with.
    playoffs, middle, danger, relegation, ending: int

func zones(table: LeagueTable): Zones =
  let count = table.lines.len
  Zones(playoffs: table.goUp, middle: table.goUp + table.playToGoUp,
        danger: count - table.goDown - table.playToStay, relegation: count - table.goDown,
        ending: count)

func judgeTop(table: LeagueTable; zones: Zones; plan: LeaguePlan): seq[Verdict] =
  ## Who is certain to go up or to play for it.
  func listSafe(kind: VerdictKind; first: int): seq[Verdict] =
    ## The teams above a line that nobody from there on can catch.
    result = @[]
    for line in 0 ..< first:
      if not table.canBeCaught(line, first ..< zones.ending):
        result.add Verdict(kind: kind, line: line)
  let promoted = if promotions in plan.leftForLater: @[]
                 else: listSafe(winsPromotion, zones.playoffs)
  let players = if table.playToGoUp > 0: listSafe(reachesPlayoffs, zones.middle) else: @[]
  if lostHopes in plan.leftForLater: players & promoted else: promoted & players

func judgeBottom*(table: LeagueTable; kind: VerdictKind; first: int): seq[Verdict] =
  ## Who is below a line and cannot come above it any more.
  result = @[]
  for line in first ..< table.lines.len:
    if not table.canCatch(line, 0 ..< first): result.add Verdict(kind: kind, line: line)

func judge*(table: LeagueTable; plan: LeaguePlan; leaderIsReserveTeam = false): seq[Verdict] =
  ## All that is certain now, in the order to tell it. Reserve teams cannot win a league.
  let zones = table.zones
  let isShared = plan.titleRule == byPlayoff and table.hasSamePoints(0, 1)
  if not table.canBeCaught(0, 1 ..< zones.ending) and not isShared and not leaderIsReserveTeam:
    result.add Verdict(kind: winsTitle, line: 0)
  result.add table.judgeTop(zones, plan)
  if table.goUp > 0 and lostHopes notin plan.leftForLater:
    result.add table.judgeBottom(cannotGoUp, zones.middle)
  if table.playToStay > 0: result.add table.judgeBottom(hasToPlayToStay, zones.danger)
  if relegations notin plan.leftForLater:
    for verdict in table.judgeBottom(goesDownNow, zones.relegation):
      if plan.division != italianFirst or
          not table.hasSamePoints(verdict.line, zones.relegation - 1): result.add verdict
