## The best players of a competition.

import std/options
import ../sim/[games, teams]
import ../sim/competitions/best_players
import display, languages, list_pages, menu, names, page, rating, wording

const
  columns = [2, 10, 8, 2]
  (firstPlayerTarget, firstClubTarget) = (2, 3) ## those of the next row are two higher
  buttons: array[PlayerTable, Text] = [
    english"Top Average Ratings", english"Top Goalscorers", english"Most Goal Assists",
    english"Most M-O-M Awards", english"Worst Discipline"]
  titles: array[PlayerTable, Text] = [
    english"Top Average Ratings", english"Top Goalscorers", english"Most Goal Assists",
    english"Most Man Of Match Awards", english"Worst Discipline"]

func describeKind(game: Game; id: CompetitionId): string =
  ## All international competitions share their tables, and so do the European ones.
  case game.competitions[id].kind
  of international: tr"International Matches"
  of european: tr"European Competition"
  of league, domesticCup: game.competitions[id].name

func playerTablesMenu*(lettering: Lettering; game: Game; competition: CompetitionId): Page =
  ## Where the player chooses one of the tables.
  var menu = Menu(title: game.describeKind(competition),
                  colors: game.competitions[competition].colors, subtitle: tr"Player Tables")
  for table, text in buttons: menu.items.add MenuItem(text: text.tr, number: ord(table))
  menuPage(lettering, game, menu)

func addRow(page: var Page; game: Game; competition: CompetitionId; table: PlayerTable;
            row: RankedPlayer; line: int; place: string) =
  ## One player, with their club, or their country in international matches.
  let cells = columns.cells(line)
  let player = game.players[row.player]
  let team = if game.competitions[competition].kind == international: player.nation
             else: player.club
  page.addNumber(cells[0], place)
  page.addTarget(firstPlayerTarget + 2 * line, cells[1], player = some(row.player))
  let isOwn = player.club.isSome and game.isLedByHuman(player.club.get)
  page.writeLeft(cells[1], " " & player.fullName, style(large, if isOwn: softYellow else: silver))
  page.addTarget(firstClubTarget + 2 * line, cells[2], club = team)
  if team.isSome:
    page.writeLeft(cells[2], " " & game.clubs[team.get].englishShortName, style(medium, lightCyan))
  page.addValue(cells[3], if table == byRating: row.value.describeRating else: $row.value)

func playerTablePage*(lettering: Lettering; game: Game; competition: CompetitionId;
                      table: PlayerTable; rows: seq[RankedPlayer]; pages: Pages;
                      writesWrongPlaces = false): Page =
  ## A page of a table.
  result = listPage(lettering, game, game.describeKind(competition),
                    game.competitions[competition].colors, titles[table].tr, pages)
  let shown = pages.rowsShown(rows.len)
  for i in shown:
    result.addRow(game, competition, table, rows[i], i - shown.a,
                  (i + 1).ordinal(isWrongFrom111 = writesWrongPlaces))

func emptyPlayerTable*(game: Game; id: CompetitionId): Message =
  let text = tr"No table to view"
  template shared(typical: FamousCompetition): Message =
    Message(heading: game.describeKind(id), isLine: true, text: text,
            colors: some(game.competitions[game.famous[typical]].colors))
  case game.competitions[id].kind
  of international: shared(worldCup)
  of european: shared(championsLeague)
  of league, domesticCup: Message(competition: some(id), text: text, isLine: true)
