## The pages of the database editor, and what is wrong with a database.

import std/[options, sequtils, strutils]
import ../io/databases
import ../sim/games
import ../sim/start/team_intake
import display, languages, list_pages, menus, page, page_parts

# --- Database faults ---
# Telling the player why no game can be made from a database.

const mostFaults = 6 ## that the page has room for

func describe*(error: DatabaseError): string =
  ## Why a file cannot be read.
  case error.problem
  of noDatabase: tr("it is damaged, or no database", context = "The file ... cannot be read: ...")
  of differentParts:
    tr("its two parts do not have the same fields", context = "The file ... cannot be read: ...")
  of lacksField:
    tr("it has no field <{field}>", context = "The file ... cannot be read: ...",
       field = error.field)

func tellUnreadable*(error: DatabaseError; heading, folder: string): Message =
  Message(heading: heading, title: tr"Mistakes in the Database",
          text: tr("The files in <{folder}> cannot be read: {reason}.", folder = folder,
                   reason = error.describe))

func describe(fault: DatabaseFault): string =
  case fault.kind
  of unreadableFile:
    tr("The file {file} cannot be read: {reason}.", file = fault.name.toUpperAscii,
       reason = fault.reason)
  of lacksCountry: tr("There is no country called <{country}>.", country = fault.name)
  of wrongClubCount:
    tr("The division <{division}> has {number} clubs, and needs {needed}.", division = fault.name,
       number = fault.clubs, needed = fault.neededClubs)

func tellFaults*(faults: seq[DatabaseFault]; heading, folder: string): Message =
  ## What is wrong, as far as there is room for it.
  let shown = faults[0 ..< min(faults.len, mostFaults)]
  let rest = faults.len - shown.len
  let start = tr("A game with these leagues cannot be made from this database. Its files are in " &
                 "<{folder}>.", folder = folder)
  var texts = start & shown.map(describe)
  if rest > 0:
    texts.add trCount(rest, "There is {count} more mistake.", "There are {count} more mistakes.")
  Message(heading: heading, title: tr"Mistakes in the Database", text: texts.join(" >"))

# --- Database pages ---
# The pages of the database editor.

type
  FieldRow* = object
    ## A field of a record, and what is in it.
    name*, value*: string
    color*: Option[PaletteColor] ## if that is a color
  WordRow* = object
    ## Something that can be chosen for a field.
    text*: string
    color*: Option[PaletteColor]
    isChosen*: bool ## already, where several can be
  RecordRow* = object
    ## Somebody in a list, or a team, and what is in some fields.
    name*: string
    values*: seq[WordRow]
  RecordsShown* = object
    ## A page of a list of records.
    title*, subtitle*: string
    fields*: seq[string] ## the headings of the columns behind the names
    sortedBy*: Option[int] ## the column, where 0 is that of the names
    rows*: seq[RecordRow]
    pages*: Pages
    isChoice*: bool ## One of them is wanted for a field, so that nothing can be changed here.

const
  statisticsTarget* = 10 ## on the menu, after what can be changed
  firstRowTarget* = 2
  firstHeadTarget* = 20 ## of the names, and then those of the other columns
  (fieldsTarget*, deleteTarget*) = (30, 31)
  firstValueTarget* = 200
  mostColumns* = 5 ## behind the names
  listButtons = area(0, 57, 240, 21)
  fieldsArea = area(539, 57, 101, 21)
  adviceArea = area(20, 423, 601, 20)
  (numberWeight, recordWeight, otherWeight) = (6, 28, 52)
  fieldColumns = 2
  fieldLines = 16
  fieldsPerPage* = fieldColumns * fieldLines
  fieldWeights = [4, 5]
  wordColumns = 4
  wordLines = 15
  wordsPerPage* = wordColumns * wordLines
  gridArea = area(20, 105, 601, 331)
  gridMargin = 2
  sampleWidth = 24 ## of a color
  gap = 4

func databaseMenu*(lettering: Lettering; kinds: openArray[string]): Page =
  ## Which part of the database to change, or whether to see what is in it.
  var menu = Menu(photo: anyPhoto, title: editItem.trName)
  for number, kind in kinds: menu.items.add MenuItem(text: kind, number: number)
  menu.items.add MenuItem(text: tr"Statistics", number: statisticsTarget)
  menuPage(lettering, Game(), menu)


func gridPage(lettering: Lettering; title, subtitle, corner: string; pages: Pages): Page =
  ## A page for many small things in columns.
  result = newPage(lettering)
  result.addTitle(title)
  result.addSubtitle(subtitle)
  if pages.count > 1:
    result.addPageCount(pages.shown, pages.count)
    result.addBottom(previousTarget, nextTarget)
  else: result.addDone
  result.addShade(gridArea)
  result.addCorner(corner)
  result.opening.start = some(firstRowTarget)

func gridCell(i, columns, lines: int): Area =
  gridArea.inside(gridMargin).columns(columns)[i div lines].rows(lines)[i mod lines].inside(1)

func writeValue(page: var Page; place: Area; text: string; color: Option[PaletteColor];
                style: Style) =
  ## Write a word, behind a sample if it is that of a color.
  var place = place
  if color.isSome:
    page.addBox(area(place.x, place.y + 1, sampleWidth, place.height - 3), box(color.get))
    place.x += sampleWidth + gap
    place.width -= sampleWidth + gap
  page.writeLeft(place, text, style)

func valueTarget*(row, column: int): int = firstValueTarget + mostColumns * row + column
  ## That of a value in a list.

func placeOfValue*(number: int): tuple[row, column: int] =
  ((number - firstValueTarget) div mostColumns, (number - firstValueTarget) mod mostColumns)

func addButtons(page: var Page; shown: RecordsShown) =
  ## What can be done with the list, and how to do the rest.
  if shown.isChoice:
    page.addCorner(tr("None", context = "no club"))
    return
  page.addBar(listButtons, [barButton(some(cornerTarget), @[tr"Add"], tiny),
                            barButton(some(deleteTarget), @[tr"Delete Several"], tiny)])
  page.addBar(fieldsArea, [barButton(some(fieldsTarget), @[tr"Fields"], tiny)])
  page.writeCentered(adviceArea, [tr("Choose a name to see all fields, a value to change it, or " &
                                     "a heading to sort the list.")], style(small, white))

func recordsPage*(lettering: Lettering; shown: RecordsShown): Page =
  ## Some records in columns, which the player has chosen.
  result = listPage(lettering, Game(), shown.title, titleColors, shown.subtitle, shown.pages)
  result.addButtons(shown)
  let count = max(shown.fields.len, 1)
  let weights = @[numberWeight * count, recordWeight * count] & repeat(otherWeight, count)
  let first = shown.pages.rowsShown(int.high).a + 1
  let headSize = if count > 3: tiny else: small
  for i, cell in weights.headerCells(rowsPerPage + 1)[1 .. shown.fields.len + 1]:
    result.addTarget(firstHeadTarget + i, cell)
    result.writeLeft(cell, if i == 0: tr("Name", context = "heading of a column")
                           else: shown.fields[i - 1],
                     style(headSize, if shown.sortedBy == some(i): white else: softYellow))
  for i, row in shown.rows:
    let cells = weights.headerCells(rowsPerPage + 1, i + 1)
    result.addNumber(cells[0].inside(2), $(first + i))
    result.addTarget(firstRowTarget + i, if shown.isChoice: cells[1].upTo(cells[^1]) else: cells[1])
    result.writeLeft(cells[1], row.name, style(large, silver))
    for column, value in row.values:
      if not shown.isChoice: result.addTarget(valueTarget(i, column), cells[column + 2])
      result.writeValue(cells[column + 2], value.text, value.color, style(small, orange))
  result.opening.start = some(firstRowTarget)

func recordPage*(lettering: Lettering; title, subtitle: string; fields: seq[FieldRow];
                 pages: Pages): Page =
  ## The fields of a record that are on this page. Each can be changed.
  result = gridPage(lettering, title, subtitle, tr"Delete", pages)
  for i, field in fields:
    let place = gridCell(i, fieldColumns, fieldLines)
    let cells = place.columns(fieldWeights)
    result.addTarget(firstRowTarget + i, place)
    result.writeLeft(cells[0], field.name, style(small, softYellow))
    result.writeValue(cells[1], field.value, field.color, style(small, silver))

func wordsPage*(lettering: Lettering; title, subtitle: string; words: seq[WordRow];
                pages: Pages): Page =
  ## What can be chosen for a field.
  result = gridPage(lettering, title, subtitle,
                    tr("None", context = "nothing is chosen for a field"), pages)
  for i, word in words:
    let place = gridCell(i, wordColumns, wordLines)
    result.addTarget(firstRowTarget + i, place)
    result.writeValue(place, word.text, word.color,
                      style(small, if word.isChosen: softYellow else: silver))

# --- Statistics ---

type
  StatisticsTopic* = enum
    overviewTopic = "Overview", abilityTopic = "Abilities", skillTopic = "Skills",
    countryTopic = "Countries"
  StatisticsRow* = tuple[name: string; numbers: seq[string]]

const
  firstTopicTarget* = 2
  topicBar = area(20, 65, 601, 31)
  nameWeight = 3 ## of a column, where one with numbers has 1

func statisticsPage*(lettering: Lettering; topic: StatisticsTopic; heads: seq[string];
                     rows: seq[StatisticsRow]; pages: Pages): Page =
  ## A part of what there is to know about a database: these rows of a table.
  result = newPage(lettering)
  result.addTitle(tr"Statistics")
  result.addTabs(topicBar, toSeq(StatisticsTopic).mapIt((firstTopicTarget + ord(it), @[it.trName])),
                 firstTopicTarget + ord(topic))
  result.addShade(listArea)
  if pages.count > 1:
    result.addPageCount(pages.shown, pages.count)
    result.addBottom(previousTarget, nextTarget)
  else: result.addDone
  result.letTurnTabs(toSeq(StatisticsTopic).mapIt(firstTopicTarget + ord(it)),
                     firstTopicTarget + ord(topic))
  let weights = nameWeight & repeat(1, heads.len)
  for i, cell in weights.headerCells(rowsPerPage + 1)[1 .. ^1]:
    result.writeCentered(cell, [heads[i]], style(small, softYellow))
  for line, row in rows:
    let cells = weights.headerCells(rowsPerPage + 1, line + 1)
    result.writeLeft(cells[0], " " & row.name, style(large, silver))
    for i, number in row.numbers: result.writeCentered(cells[i + 1], [number], style(large, orange))
