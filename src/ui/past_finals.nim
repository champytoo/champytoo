## The page with the winners of a competition in earlier years.

import std/options
import ../sim/games
import ../sim/competitions/competition_past
import display, languages, list_pages, page

const
  lines = rowsPerPage + 2 ## with the header, and half a line above and below the others
  headers = [english"Winners", english"Runners up", english"Host nation"]
  firstTarget = 2 ## those of the next row are three higher

func addRow(page: var Page; game: Game; final: PastFinal; cells: seq[Area]; line: int) =
  ## How it ended in one year.
  page.addNumber(cells[0], $final.year)
  let teams = [(final.winner, if final.isShared: silver else: lightCyan), (final.runnerUp, silver),
               (final.host, orange)]
  for i, cell in cells[1 .. ^1]:
    let (team, color) = teams[i]
    page.addTarget(firstTarget + headers.len * line + i, cell, club = team)
    if team.isSome:
      page.writeLeft(cell, " " & game.clubs[team.get].englishShortName, style(large, color))

func pastFinalsPage*(lettering: Lettering; game: Game; competition: CompetitionId;
                     finals: seq[PastFinal]; pages: Pages): Page =
  ## A dozen of the years, the latest first.
  let weights = if game.competitions[competition].kind == international: @[1, 4, 4, 4]
                else: @[1, 4, 4]
  result = listPage(lettering, game, competition, tr"Competition History", pages, isCounted = false)
  let header = weights.headerCells(lines)
  for i, cell in header[1 .. ^1]:
    result.addBox(cell, box(lightGray))
    result.writeLeft(cell, " " & headers[i].tr, style(small, black).onBox(lightGray))
  let shown = pages.rowsShown(finals.len)
  for i in shown:
    var cells = weights.cells(i - shown.a + 1, lines)
    for cell in cells.mitems: cell.height = header[0].height # all rows are as high as the first
    result.addRow(game, finals[i], cells, i - shown.a)

func noPastFinals*(competition: CompetitionId): Message =
  Message(competition: some(competition), text: tr"No history available", isLine: true)
