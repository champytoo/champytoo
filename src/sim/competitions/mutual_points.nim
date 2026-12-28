## Teams with the same points, told apart by the matches between them.

import ../[lists, swap_sorting]
import ../matches/matches
import fixtures, tables

const (winPoints, drawPoints) = (2, 1)

func findTied(table: LeagueTable; border: int): Slice[int] =
  ## All lines with as many points as those on each side of a border in the table.
  result = border - 1 .. border
  while result.a > 0 and table.hasSamePoints(result.a - 1, border - 1): dec result.a
  while result.b < table.lines.high and table.hasSamePoints(result.b + 1, border): inc result.b

func compareTied*(table: var LeagueTable; border: int; matches: seq[Fixture]): Slice[int] =
  ## Order those with the same points at a border by the points from their own matches, and return
  ## which lines they have.
  result = table.findTied(border)
  for match in matches:
    var lines: array[MatchSide, int] = [-1, -1]
    for line in result:
      for side in MatchSide:
        if table.lines[line].club == match.teams[side]: lines[side] = line
    if lines[homeSide] < 0 or lines[awaySide] < 0: continue
    let (home, away) = (match.goals[homeSide], match.goals[awaySide])
    if home == away:
      for side in MatchSide: table.lines[lines[side]].mutualPoints += drawPoints
    else:
      let winner = if home > away: homeSide else: awaySide
      table.lines[lines[winner]].mutualPoints += winPoints
  table.lines.toOpenArray(result.a, result.b).sortBySwapping(proc (one, other: Standing): bool =
    one.mutualPoints > other.mutualPoints)
