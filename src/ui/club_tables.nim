## The tables of clubs: how they have played lately, and how many come to see them.

import std/[options, strutils]
import ../sim/[club_tables, clubs, games, teams]
import bars, display, page, wording

const
  titles: array[ClubTableKind, string] = ["Team Form", "Average Attendance"]
  rowsPerPage* = 12
  listArea = area(20, 120, 601, 301)
  listMargin = 2
  # Behind the name there is an empty column.
  weights: array[ClubTableKind, seq[int]] = [@[2, 10, 4, 3, 3], @[2, 10, 7, 3]]
  firstClubTarget = 2
  (previousTarget*, nextTarget*) = (0, 1)
  formPitch = 11 ## so that the results of all clubs are below each other
  resultLetters = [(winForm, "W"), (scoreDrawForm, "X"), (goallessForm, "D"), (lossForm, "L")]

func describe(form: Form): string =
  ## A letter for each of the last matches, the oldest first.
  for i in countdown(form.high, 0):
    for (value, letter) in resultLetters:
      if form[i] == value: result.add letter
  result = result.alignLeft(form.len)

func addRow(page: var Page; game: Game; kind: ClubTableKind; row: ClubTableRow; place: string;
            line: int; columns: seq[Area]) =
  ## One club.
  let club = game.clubs[row.club]
  page.addButton(columns[0], [place], none(int), style(small, cyan), box(darkBlue))
  page.addTarget(firstClubTarget + line, columns[1], club = some(row.club))
  page.writeLeft(columns[1], " " & club.englishLongName,
                 style(large, if game.isLedByHuman(row.club): softYellow else: silver))
  case kind
  of byForm:
    for i, form in [club.homeForm, club.awayForm]:
      page.addButton(columns[3 + i], [form.describe], none(int),
                     style(tiny, black).spaced(formPitch), box(gray))
  of byCrowds:
    page.addButton(columns[3], [insertSep($row.value, ',')], none(int), style(small, black),
                   box(gray))

func clubTablePage*(lettering: Lettering; game: Game; competition: CompetitionId;
                    kind: ClubTableKind; rows: seq[ClubTableRow]; shown, count: int;
                    writesWrongPlaces = false): Page =
  ## One of the `count` pages of a table.
  result = newPage(lettering)
  result.addTitle(game.competitions[competition].name, game.competitions[competition].colors)
  result.addSubtitle(titles[kind])
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if count > 1: result.addPageCount(shown, count)
  result.addShade(listArea)
  let inner = listArea.inside(listMargin)
  let down = inner.down.split(rowsPerPage + 1)
  let across = inner.across.split(weights[kind])
  let first = (shown - 1) * rowsPerPage
  for line in 0 ..< min(rowsPerPage, rows.len - first):
    let row = Stretch(start: down[line].start + down[0].size div 2, size: down[line].size)
    var columns: seq[Area]
    for part in across: columns.add area(part, row)
    let place = (first + line + 1).ordinal(isWrongFrom111 = writesWrongPlaces)
    result.addRow(game, kind, rows[first + line], place, line, columns)
  result.addBottom(previousTarget, nextTarget)

func emptyClubTable*(competition: CompetitionId): Message =
  Message(competition: some(competition), text: "No table to view", isLine: true)
