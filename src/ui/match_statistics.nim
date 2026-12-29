## A match in numbers: shots, set pieces, and who won the ball where.

import std/options
import ../sim/matches/[matches, pitch]
import languages, page, report_frame

const
  columnWeights = [1, 4, 1]
  sideColumns: array[MatchSide, int] = [0, 2] ## on both sides of the names
  rowCount = 10 ## half of one is free above the numbers, and half below
  evenShare = 50 ## percent, where nobody has tried anything
  firstShare = 5 ## the first row with shares
  # The zones of each third of the pitch.
  (back, middle, front) = (1 .. 8, 9 .. 16, 17 .. 24)

func share(match: Match; zones: Slice[int]): int =
  ## How much of all that was tried in some zones the home side did, in percent. The zones
  ## count from its own goal.
  var own, all: int
  for zone in zones:
    let tried = match.teams[homeSide].zonesTried[zone]
    own += tried
    all += tried + match.teams[awaySide].zonesTried[zone.seenByOpponent]
  if all == 0: evenShare else: own * 100 div all

func listNumbers(match: Match): seq[tuple[name: string; numbers: array[MatchSide, string]]] =
  ## All rows of the page.
  template both(count: untyped): array[MatchSide, string] =
    var numbers: array[MatchSide, string]
    for side, team {.inject.} in match.teams: numbers[side] = $count
    numbers
  func shares(home, away: Slice[int]): array[MatchSide, string] =
    [$match.share(home) & "%", $(100 - match.share(away)) & "%"]
  @[(tr"Shots on goal", both(team.shotsOnTarget + team.shotsOffTarget)),
    (tr"On target", both(team.shotsOnTarget)), (tr"Off target", both(team.shotsOffTarget)),
    (tr"Corners", both(team.corners)), (tr"Free Kicks", both(team.freeKicks)),
    (tr"Defence", shares(back, front)), (tr"Midfield", shares(middle, middle)),
    (tr"Attack", shares(front, back)),
    (tr"Overall", shares(back.a .. front.b, back.a .. front.b))]

func addStatistics*(page: var Page; match: Match) =
  ## Everything that the page tells.
  let columns = reportArea.inside(reportMargin).columns(columnWeights)
  let rows = reportArea.inside(reportMargin).down.split(rowCount)
  let shift = rows[0].size div 2
  let all = match.listNumbers
  for i, (name, numbers) in all:
    let height = rows[if i < firstShare: i else: i + 1].size
    let down = Stretch(start: rows[i].start + shift, size: height)
    let color = if i in [0, all.high]: white else: lightCyan
    for side, column in sideColumns:
      let area = area(columns[column].across, down)
      page.addButton(area, [numbers[side]], none(int), style(medium, color),
                     box(darkBlue))
    page.writeCentered(area(columns[1].across, down), [name], style(large, silver))
