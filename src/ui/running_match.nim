## The page of a match that is going on: the score, the clock and what happened so far. Comments
## appear in the middle of it, and below them is who had the ball near the other's goal lately.

import std/[options, strutils, unicode]
import ../sim/games
import ../sim/matches/matches
import comments, languages, match_incidents, page, page_parts, preferences

type
  Pressure* = array[30, MatchSide]
    ## The side that had the ball near the other's goal, the last time first.
  Voice* = enum
    ## How a comment is shown.
    normal, loud, loudInverted

const
  clockPart = 0
  commentPart = 1
  speedPart = 2
  clockArea = area(270, 55, 100, 30)
  speedArea = area(260, 93, 120, 19)
  pressureTitleArea = area(10, 401, 620, 12)
  pressureArea = area(10, 414, 621, 31)
  scaleMargin = 50
  scaleTop = 7
  markTop = 2
  markBottom = 5

  commentColumns = [1, 30, 1]
  commentRows = 7
  commentRow = 3
  mostLettersInRow = 45
  mostLettersInFirstRow = 40
  periodNames: array[Period, Text] = [
    english"First Half", english"Second Half", english"Extra Time/First Half",
    english"Extra Time/Second Half", english"Penalty Shoot out"]
  announcement = Colors(text: white, background: gray) ## a comment about neither team

func rowArea(area: Area): Area =
  ## Where a comment of one row is.
  area.columns(commentColumns)[1].rows(commentRows)[commentRow]

func rowsArea(area: Area): Area =
  ## Where a comment of two rows is.
  let rows = area.columns(commentColumns)[1].rows(commentRows)
  let y = (3 * rows[commentRow - 1].y + 5 * rows[commentRow].y) div 8
  area(rows[commentRow].x, y, rows[commentRow].width, rows[commentRow].height * 7 div 4)

func addClock(page: var Page; match: Match) =
  page.putBack(clockArea, clockPart)
  # With equal room for all digits it does not jump sideways.
  let digitRoom = page.lettering.width("0", title)
  page.writeCentered(clockArea, [$match.minute], style(title, softYellow).spaced(digitRoom))

func addMarks(page: var Page; left, middle, right: int) =
  ## The ends and the middle of the scale.
  for x in [left, middle, right]:
    page.addLine(x, pressureArea.y + markBottom, x, pressureArea.y + markTop, softYellow)

func addPressure(page: var Page; match: Match; pressure: Pressure) =
  ## How the last passages near a goal are shared, as two parts of a bar.
  page.writeCentered(pressureTitleArea, [tr"Attacking Possession Last 5 Mins"], style(tiny, silver))
  page.addBox(pressureArea, box(gray))
  let left = pressureArea.x + scaleMargin
  let right = pressureArea.x + pressureArea.width - scaleMargin
  let top = pressureArea.y + scaleTop
  let bottom = pressureArea.y + pressureArea.height - scaleTop
  page.addMarks(left, left + (right - left + 1) div 2, right)
  let (shadow, light) = (gray.darken(2), gray.lighten(2))
  page.addLine(left, bottom, left, top, shadow)
  page.addLine(left, top, right, top, shadow)
  page.addLine(left, bottom, right, bottom, light)
  page.addLine(right, bottom, right, top, light)
  var count = 0
  for side in pressure: count += ord(side == homeSide)
  let border = left + 1 + (right - left - 2) * (100 * count div pressure.len) div 100
  func addPart(page: var Page; start, last: int; side: MatchSide) =
    page.strokes.add Stroke(kind: fillStroke, color: match.teams[side].colors.background,
                            area: area(start, top + 1, last - start + 1, bottom - top - 1))
  page.addPart(left + 1, border, homeSide)
  page.addPart(border, right - 1, awaySide)

func addGround(page: var Page; game: Game; match: Match) =
  ## The part of the match, and where it is. While it is played, a click anywhere only stops it.
  let isSudden = match.rules.afterDraw == suddenDeath and
    match.period in {firstExtraTime, secondExtraTime}
  let name = periodNames[match.period].tr
  let period = if isSudden: tr("Sudden Death {period}", period = name) else: name
  let text = tr("{period} From {ground}", period = period, ground = game.describeGround(match))
  page.addBar(bottomBar, [barButton(none(int), @[text], large)])
  page.isOnlyWatched = true

func runningPage*(lettering: Lettering; game: Game; report: MatchReport; pressure: Pressure;
                  isKickOff: bool; leavesTraces = false): Page =
  ## The whole page. Before a kick-off it waits for a click, and `playPage` follows. In the original
  ## what is put back after a comment is too narrow, so that a trace of it stays at the right.
  template match: untyped = report.match
  result = newPage(lettering)
  result.addTeams(game, match)
  result.keep(clockArea, clockPart)
  if not isKickOff: result.addClock(match)
  result.addNotes(match.describeScore(hasShootout = match.period == shootout), report.occasion)
  result.addShade(reportArea)
  result.addIncidents(game, report)
  let widest = if leavesTraces: innerReportArea else: reportArea
  result.keep(widest.rowsArea.inside(-2), commentPart)
  result.addPressure(match, pressure)
  if isKickOff:
    result.addBar(bottomBar, [barButton(some(doneTarget), @[tr"Kick Off"], large)])
    result.opening.start = some(doneTarget)
  else: result.addGround(game, match)

func playPage*(lettering: Lettering; game: Game; match: Match): Page =
  ## What changes on the page once somebody has clicked.
  result = newPage(lettering)
  result.addGround(game, match)

func clockPage*(lettering: Lettering; match: Match): Page =
  ## What changes when a minute is over.
  result = newPage(lettering)
  result.addClock(match)

func speedPage*(lettering: Lettering; speed: MatchSpeed; isOverOther: bool): Page =
  ## A note of how fast the match goes from now on. It can be over another one, or over the page,
  ## which comes back after it.
  result = newPage(lettering)
  if not isOverOther: result.keep(speedArea.coveredByBox, speedPart)
  let text = if speed == normalSpeed: tr"Normal speed" else: tr("{speed} speed", speed = speed)
  result.addTextBox(speedArea, text, style(medium, softYellow), box(darkBlue))

func withoutSpeed*(lettering: Lettering): Page =
  ## What changes when that note goes.
  result = newPage(lettering)
  result.putBack(speedArea.coveredByBox, speedPart)

func pressurePage*(lettering: Lettering; match: Match; pressure: Pressure): Page =
  ## What changes when a side comes near the other's goal.
  result = newPage(lettering)
  result.addPressure(match, pressure)

func withoutComment*(lettering: Lettering): Page =
  ## What changes when the last comment goes.
  result = newPage(lettering)
  result.putBack(reportArea.rowsArea, commentPart)

func colorsOf(match: Match; comment: Comment): Colors =
  ## A comment about a card has the color of that.
  if comment.number in yellowComments: Colors(text: black, background: softYellow)
  elif comment.number in redComments: Colors(text: black, background: brightRed)
  elif comment.side.isNone: announcement
  else: match.teams[comment.side.get].colors

func splitForRows(text: string): seq[string] =
  ## A long comment in two rows, the first one as long as it can be.
  if text.runeLen <= mostLettersInRow: return @[text]
  let place = text.rfind(' ', last = text.runeOffset(mostLettersInFirstRow))
  if place < 0: @[text, ""] else: @[text[0 ..< place], text[place + 1 .. ^1]]

func commentPage*(lettering: Lettering; match: Match; comment: Comment; text: string;
                  voice: Voice): Page =
  ## What changes when somebody says something.
  result = newPage(lettering)
  var colors = match.colorsOf(comment)
  if voice == loudInverted: swap(colors.text, colors.background)
  var rows = text.splitForRows
  if voice != normal:
    for row in rows.mitems: row = row.toUpper
  else: rows[0] = rows[0].capitalize
  let area = if rows.len > 1: reportArea.rowsArea else: reportArea.rowArea
  if rows.len == 1: result.putBack(area, commentPart)
  result.addBox(area, box(colors.background))
  result.writeCentered(area, rows, style(larger, colors.text).onBox(colors.background))
