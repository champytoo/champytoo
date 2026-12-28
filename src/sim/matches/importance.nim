## How important a match is for a team, from 1 to 20.

import std/[algorithm, options]
import ../teams
import ../clubs/distances
import ../competitions/[competition_ranks, tables]
import contests

const
  # The later the round of a great cup, the more its importance counts, in percent.
  roundShares = [(64, 75), (32, 80), (16, 85), (8, 90), (4, 95)]
  near = 50 ## a neighbour is less far away
  mostRespect = 50 ## what a much better opponent adds, in tenths

func expectPoints(table: LeagueTable; line: Standing): int =
  ## What a team will have in the end if it goes on like this.
  if line.played == 0: 0 else: table.matches * line.points div line.played

func findGoals(table: LeagueTable; fate: Fate): seq[int] =
  ## The places, counted from 0, that a team still wants to reach or to stay above.
  let count = table.lines.len
  result = @[]
  if fate != champion: result.add 0
  if table.goUp > 0 and fate notin {champion, goesUp}: result.add table.goUp - 1
  if table.playToGoUp > 0 and fate notin {champion, goesUp, inPlayoffs}:
    result.add table.goUp + table.playToGoUp - 1
  if table.playToStay > 0 and fate notin {inPlayoffs, goesDown}:
    result.add count - table.goDown - table.playToStay - 1
  if table.goDown > 0 and fate != goesDown: result.add count - table.goDown - 1

func findTension(table: LeagueTable; line: Standing): int =
  ## How much a team needs its points, in percent: all that it can still win for a place that it
  ## only just reaches. Early in the season it matters less.
  var expected: seq[int]
  for other in table.lines: expected.add table.expectPoints(other)
  expected.sort(Descending)
  let most = line.points + table.pointsPerWin * (table.matches - line.played)
  for goal in table.findGoals(line.fate):
    if expected[goal] in line.points + 1 .. most:
      result = max(result, 100 * (expected[goal] - line.points) div (most - line.points))
  let lateSeason = 3 * table.matches div 4
  result = result * min(line.played, lateSeason) div lateSeason

func findRoundShare(game: Game; id: CompetitionId): int =
  ## What a match of a cup counts, by how many teams are left. In final tournaments all count fully.
  if game.isMajor(id) and id notin [game.famous[worldCup], game.famous[europeanChampionship]]:
    for (teams, share) in roundShares:
      if game.competitions[id].teamsLeft >= teams: return share
  100

func isNeighbour(game: Game; one, other: ClubId): bool =
  ## Are both teams from the same town?
  game.countryOf(one) == game.countryOf(other) and game.clubs[one].town == game.clubs[other].town

func findImportance*(contest: Contest; side: MatchSide; table: Option[LeagueTable]): int =
  ## The importance of the match for a team, which has a line in the table if there is one.
  template game: untyped = contest.game
  let id = contest.match.competition.get
  let (own, other) = (contest.team(side).club.get, contest.team(side.other).club.get)
  result = 10 * game.competitions[id].importance
  if table.isSome: result += table.get.findTension(table.get.findLine(own).get)
  else: result = result * game.findRoundShare(id) div 100
  let distance = game.clubs[own].findDistance(game.clubs[other])
  if game.isNeighbour(own, other): result *= 2
  elif distance.isSome and distance.get < near: result = result * (20 - distance.get div 5) div 10
  let respect = game.clubs[other].standing - game.clubs[own].standing
  result = clamp((result + clamp(respect, 0, mostRespect)) div 10, 1, 20)
