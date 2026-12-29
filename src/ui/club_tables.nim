## The tables of clubs: how they have played lately, and how many come to see them.

import std/[options, strutils]
import ../sim/[clubs, games, teams]
import ../sim/competitions/club_tables
import display, languages, list_pages, page, wording

const
  titles: array[ClubTableKind, Text] = [english"Team Form", english"Average Attendance"]
  # Behind the name there is an empty column.
  weights: array[ClubTableKind, seq[int]] = [@[2, 10, 4, 3, 3], @[2, 10, 7, 3]]
  firstClubTarget = 2
  formPitch = 11 ## so that the results of all clubs are below each other
  resultLetters = [(winForm, "W"), (scoreDrawForm, "X"), (goallessForm, "D"), (lossForm, "L")]

func describe(form: Form): string =
  ## A letter for each of the last matches, the oldest first.
  for i in countdown(form.high, 0):
    for (value, letter) in resultLetters:
      if form[i] == value: result.add letter
  result = result.alignLeft(form.len)

func addRow(page: var Page; game: Game; kind: ClubTableKind; row: ClubTableRow; place: string;
            line: int) =
  ## One club.
  let cells = weights[kind].cells(line)
  let club = game.clubs[row.club]
  page.addNumber(cells[0], place)
  page.addTarget(firstClubTarget + line, cells[1], club = some(row.club))
  page.writeLeft(cells[1], " " & club.englishLongName,
                 style(large, if game.isLedByHuman(row.club): softYellow else: silver))
  case kind
  of byForm:
    for i, form in [club.homeForm, club.awayForm]:
      page.addButton(cells[3 + i], [form.describe], none(int),
                     style(tiny, black).spaced(formPitch), box(gray))
  of byCrowds: page.addValue(cells[3], insertSep($row.value, ','))

func clubTablePage*(lettering: Lettering; game: Game; competition: CompetitionId;
                    kind: ClubTableKind; rows: seq[ClubTableRow]; pages: Pages;
                    writesWrongPlaces = false): Page =
  ## One of the pages of a table.
  result = listPage(lettering, game, competition, titles[kind].tr, pages)
  let shown = pages.rowsShown(rows.len)
  for i in shown:
    let place = (i + 1).ordinal(isWrongFrom111 = writesWrongPlaces)
    result.addRow(game, kind, rows[i], place, i - shown.a)

func emptyClubTable*(competition: CompetitionId): Message =
  Message(competition: some(competition), text: tr"No table to view", isLine: true)
