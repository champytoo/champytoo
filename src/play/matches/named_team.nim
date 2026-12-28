## Can a match begin with the team that a person has named, and what is wrong with it?

import std/options
import ../../sim/matches/[contests, obstacles]
import ../../sim/teams/team_sheets
import ../../sim/transfers/foreigners
import ../../ui/[display, team_sheet]

func describeObstacles(contest: Contest; side: MatchSide; saysTooLate: bool): seq[Message] =
  ## Everybody who was named but cannot play.
  result = @[]
  for shirt in 1 .. contest.lastShirt:
    let wearer = contest.clubOf(side).shirts[shirt].wearer
    if wearer.isNone: continue
    let obstacle = contest.findObstacle(side, wearer.get)
    if obstacle.isSome:
      result.add contest.describeObstacle(side, shirt, obstacle.get, saysTooLate)

func countForeigners(contest: Contest; side: MatchSide): int =
  let team = contest.team(side).club.get
  result = 0
  for shirt in 1 .. contest.lastShirt:
    let wearer = contest.clubOf(side).shirts[shirt].wearer
    if wearer.isSome and contest.game.isForeigner(contest.game.players[wearer.get], team):
      inc result

func judgeTeam*(contest: Contest; side: MatchSide;
                saysTooLate = true): tuple[canPlay: bool; faults: seq[Message]] =
  ## The original says of whoever was signed too late that he is cup tied.
  let competition {.cursor.} = contest.game.competitions[contest.match.competition.get]
  result.faults = contest.describeObstacles(side, saysTooLate)
  result.canPlay = result.faults.len == 0
  let named = contest.countNamed(side)
  if named < contest.lastShirt:
    result.faults.add contest.describeCount(side, named)
    if named < fewestPlayers: result.canPlay = false
  let foreigners = contest.countForeigners(side)
  if foreigners > competition.foreigners:
    result.faults.add contest.describeForeigners(side, foreigners)
    result.canPlay = false
