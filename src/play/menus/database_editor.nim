## Let the player change the database that new games are made from, and see what is in it.

import std/[math, options, sequtils, strutils, tables]
import ../../io/[database_fields, databases, game_files, texts]
import ../../ui/[database_pages, display, languages, list_pages, menus, page, page_parts, wording]
import ../../world/[database_drafts, game_library]
import data_import, menus

type
  Editor = ref object
    display: Display
    library: Library
    database: Collection ## where the changes go
    draft: DatabaseDraft
    columns: array[DatabaseKind, seq[string]] ## the fields that a list shows behind the names
  RecordList = object
    ## Some records of a kind, as the player looks at them.
    kind: DatabaseKind
    words: string ## that were searched for
    rows: seq[int]
    sortedBy: Option[int] ## the column, where 0 is that of the names
    fromHighest: bool
    pages: Pages

const
  mostTypedLetters = 30
  mostClicked = 4 ## A field with so few possible numbers goes on to the next one with each click.
  colorsOfWords = colorWords.toTable

func title(): string = editItem.trName

proc tell(editor: Editor; heading, text: string) =
  editor.display.tell(Message(heading: title(), title: heading, text: text))

proc tellNotSaved(editor: Editor) =
  editor.tell(tr"Not Saved", tr("The files cannot be written to <{folder}>.",
                                folder = editor.library.ownFolder.readable))

func rowsOn[T](pages: Pages; rows: seq[T]; perPage: int): seq[T] =
  rows[pages.rowsShown(rows.len, perPage)]

func colorOf(word: string): Option[PaletteColor] =
  if word in colorsOfWords: some(PaletteColor(colorsOfWords[word])) else: none(PaletteColor)

proc askForWords(editor: Editor; kind: DatabaseKind): Option[string] =
  ## What to search for.
  let title = case kind
              of teamRecords: tr"Search Teams"
              of playerRecords: tr"Search Players"
              of managerRecords: tr"Search Managers"
  editor.display.askForText(TextRequest(title: title, mostLetters: mostTypedLetters,
    prompt: tr"A part of anything that is written there. Nothing finds all"))

func toWord(field, value: string): WordRow =
  ## What is in a field, or can be.
  WordRow(text: value, color: if field in colorFields: value.colorOf else: none(PaletteColor))

func describeSearch(kind: DatabaseKind; words: string): string =
  if words != "": return tr("Search: {words}", words = words)
  case kind
  of teamRecords: tr"All Teams"
  of playerRecords: tr"All Players"
  of managerRecords: tr"All Managers"

# --- Lists of records ---
# The player looks at some records, sorts them, and picks what to change.

proc search(editor: Editor; kind: DatabaseKind; words: string): RecordList =
  RecordList(kind: kind, words: words, rows: editor.draft.search(kind, words),
             pages: Pages(shown: 1))

proc sort(editor: Editor; list: var RecordList; column: int) =
  ## Sort a list by a column, or turn its order round if it is sorted by that already. Numbers begin
  ## with the highest one.
  let fields = editor.draft.nameField(list.kind) & editor.columns[list.kind]
  let field = fields[column]
  list.fromHighest = if list.sortedBy == some(column): not list.fromHighest
                     else: not editor.draft.files[list.kind].isText(field)
  list.sortedBy = some(column)
  editor.draft.sort(list.kind, list.rows, field, list.fromHighest)

proc readRow(editor: Editor; kind: DatabaseKind; row: int): RecordRow =
  RecordRow(name: editor.draft.nameOf(kind, row),
            values: editor.columns[kind].mapIt(it.toWord(editor.draft.files[kind].show(row, it))))

proc ask(editor: Editor; list: var RecordList; isChoice = false): int =
  ## Show a list, in the order that the player wants, until they click something else.
  while true:
    list.pages.count = list.rows.len.countPages
    list.pages.shown = min(list.pages.shown, list.pages.count)
    let rows = list.pages.rowsOn(list.rows, rowsPerPage).mapIt(editor.readRow(list.kind, it))
    editor.display.show(recordsPage(editor.display.lettering, RecordsShown(
      title: list.kind.trName, subtitle: list.kind.describeSearch(list.words),
      fields: editor.columns[list.kind], sortedBy: list.sortedBy, rows: rows, pages: list.pages,
      isChoice: isChoice)))
    result = editor.display.ask
    if result in firstHeadTarget .. firstHeadTarget + mostColumns:
      editor.sort(list, result - firstHeadTarget)
    elif not list.pages.turn(editor.display, result): return

func rowAt(list: RecordList; place: int): int =
  ## The record in a line of the page.
  list.rows[(list.pages.shown - 1) * rowsPerPage + place]

proc chooseClub(editor: Editor): Option[string] =
  ## The name of a club, "" for none, or nothing if the player gives up.
  let words = editor.askForWords(teamRecords)
  if words.isNone: return none(string)
  var list = editor.search(teamRecords, words.get)
  let number = editor.ask(list, isChoice = true)
  case number
  of doneTarget: none(string)
  of cornerTarget: some("")
  else: some(editor.draft.nameOf(teamRecords, list.rowAt(number - firstRowTarget)))

proc chooseWord(editor: Editor; field: string; words: seq[string]): Option[string] =
  ## The same for a field with only a few possibilities.
  var pages = Pages(shown: 1, count: words.len.countPages(wordsPerPage))
  while true:
    let shown = pages.rowsOn(words, wordsPerPage)
    editor.display.show(wordsPage(editor.display.lettering, title(), field,
                                  shown.mapIt(field.toWord(it)), pages))
    let number = editor.display.ask
    if pages.turn(editor.display, number): continue
    case number
    of doneTarget: return none(string)
    of cornerTarget: return some("")
    else: return some(shown[number - firstRowTarget])

func whatToType(rule: FieldRule): string =
  case rule.kind
  of date: tr"A date such as 13.8.70, or nothing"
  of month: tr"A month such as 7.96, or nothing"
  of wholeNumber:
    tr("A number from {least} to {most}", least = rule.numbers.a, most = rule.numbers.b)
  else: tr"Any text"

func explain(draft: DatabaseDraft; kind: DatabaseKind; field: string): string =
  ## What a new game makes of what is in a field, if the player could not know that.
  if kind == teamRecords:
    return if field in teamNameFields:
             tr"If you change the name, all players and managers stay with their team."
           else: ""
  if kind == playerRecords:
    case field
    of abilityField:
      return tr("How good he is now. If it is 0, each new game works it out from his potential " &
                "and his age.")
    of potentialField:
      return tr("How good he can become. If it is 0, each new game picks one that fits his club " &
                "and his country. -1 stands for a great talent. In each new game, every third " &
                "player gets another potential than here.")
    of bigOccasionField:
      return tr("If it is 0, each new game picks one at random. Every other player gets another " &
                "one than here.")
    of ageField: return tr"It only counts if there is no date of birth."
    else: discard
  if not draft.files[kind].canBeUnknown(kind, field): return ""
  tr"If it is 0, each new game makes one up."

func describeValue(draft: DatabaseDraft; kind: DatabaseKind; field, value: string): string =
  ## A value, and what it means if it is a number that stands for something else.
  template database: untyped = draft.files[kind]
  let rule = database.ruleOf(kind, field)
  let meaning =
    if rule.kind != wholeNumber: ""
    elif value == "0" and database.canBeUnknown(kind, field): tr("unknown", context = "a number")
    elif value == $notSet and field == potentialField: tr"great talent"
    elif rule.numbers == answers: (if value == "0": tr"no" else: tr"yes")
    elif rule.numbers == fits:
      case value
      of "0": tr"no"
      of "1": tr"can play there"
      else: tr"best there"
    else: ""
  if meaning == "": value else: value & ": " & meaning

proc typeValue(editor: Editor; kind: DatabaseKind; field, before: string;
               rule: FieldRule): Option[string] =
  ## A text or a number that the field can have; none if the player gives up.
  template database: untyped = editor.draft.files[kind]
  let most = if database.isText(field): min(database.mostLetters(field), mostTypedLetters)
             else: ($database.mostNumber(field)).len
  var text = before
  result = none(string)
  while true:
    let typed = editor.display.askForText(TextRequest(title: field, prompt: rule.whatToType,
                                                      note: editor.draft.explain(kind, field),
                                                      mostLetters: most, text: text))
    if typed.isNone: return
    text = typed.get.strip
    if rule.isValid(text) and text.canEncode: return some(text)
    let reason = if text.canEncode: rule.whatToType
                 else: tr"The database has no room for these letters"
    editor.tell(tr"Not Possible", tr("<{text}> cannot be here. >{reason}.", text = text,
                                     reason = reason))

proc askForValue(editor: Editor; kind: DatabaseKind; row: int; field: string): Option[string] =
  ## What a field is to have from now on.
  template database: untyped = editor.draft.files[kind]
  let rule = database.ruleOf(kind, field)
  let before = database.show(row, field)
  case rule.kind
  of anyClub: editor.chooseClub
  of oneOf, anyDivision, anyCountry, countryOrContinent:
    editor.chooseWord(field, editor.draft.listWords(rule))
  of freeText, date, month: editor.typeValue(kind, field, before, rule)
  of wholeNumber:
    if rule.numbers.len > mostClicked: editor.typeValue(kind, field, before, rule)
    else:
      let next = before.parseInt + 1
      some($(if next in rule.numbers: next else: rule.numbers.a))

proc delete(editor: Editor; kind: DatabaseKind; rows: seq[int]): bool =
  ## Take records out, if the player is sure.
  let (first, last) = (editor.draft.nameOf(kind, rows[0]), editor.draft.nameOf(kind, rows[^1]))
  let isOne = rows.len == 1
  let question = case kind
                 of teamRecords: (if isOne: tr"Delete Team" else: tr"Delete Teams")
                 of playerRecords: (if isOne: tr"Delete Player" else: tr"Delete Players")
                 of managerRecords: (if isOne: tr"Delete Manager" else: tr"Delete Managers")
  let text = if isOne: tr("Delete <{name}> ?", name = first)
             else: tr("Delete {number} records, from <{first}> to <{last}> ?",
                      number = rows.len.groupDigits, first = first, last = last)
  result = editor.display.confirm(Message(heading: title(), title: question, isLine: isOne,
                                          text: text))
  if result: editor.draft.delete(kind, rows)

proc editRecord(editor: Editor; kind: DatabaseKind; row: int): bool =
  ## Show one record until the player goes back or deletes it. Is it still there then?
  result = true
  let fields = editor.draft.files[kind].listFields
  var pages = Pages(shown: 1, count: fields.len.countPages(fieldsPerPage))
  template database: untyped = editor.draft.files[kind]
  while true:
    let shown = pages.rowsOn(fields, fieldsPerPage)
    var rows: seq[FieldRow]
    for field in shown:
      let value = database.show(row, field)
      rows.add FieldRow(name: field, value: editor.draft.describeValue(kind, field, value),
                        color: if field in colorFields: value.colorOf
                                                          else: none(PaletteColor))
    editor.display.show(recordPage(editor.display.lettering, kind.trName,
                                   editor.draft.nameOf(kind, row), rows, pages))
    let number = editor.display.ask
    if pages.turn(editor.display, number): continue
    case number
    of doneTarget: return
    of cornerTarget:
      if editor.delete(kind, @[row]): return false
    else:
      let field = shown[number - firstRowTarget]
      let value = editor.askForValue(kind, row, field)
      if value.isSome: editor.draft.change(kind, row, field, value.get)

proc addRecord(editor: Editor; list: var RecordList) =
  ## Begin with a name, and let the player fill in the rest.
  let name = editor.typeValue(list.kind, editor.draft.nameField(list.kind), "", FieldRule(
      kind: freeText))
  if name.get("") == "": return
  let row = editor.draft.add(list.kind, name.get)
  if editor.editRecord(list.kind, row): list.rows.add row

proc chooseColumns(editor: Editor; kind: DatabaseKind) =
  ## Let the player say which fields a list shows.
  template columns: untyped = editor.columns[kind]
  let fields = editor.draft.files[kind].listFields.filterIt(it != editor.draft.nameField(kind))
  var pages = Pages(shown: 1, count: fields.len.countPages(wordsPerPage))
  while true:
    let shown = pages.rowsOn(fields, wordsPerPage)
    editor.display.show(wordsPage(editor.display.lettering, kind.trName, tr"Fields in the List",
                                  shown.mapIt(WordRow(text: it, isChosen: it in columns)), pages))
    let number = editor.display.ask
    if pages.turn(editor.display, number): continue
    if number == doneTarget: return
    if number == cornerTarget: columns.setLen(0)
    else:
      let field = shown[number - firstRowTarget]
      if field in columns: columns.keepItIf(it != field)
      elif columns.len < mostColumns: columns.add field
      else: editor.tell(tr"Not Possible", tr("The list has room for {number} fields. Take " &
                                             "another one out first.", number = mostColumns))

func readRange(text: string; most: int): Option[Slice[int]] =
  ## Two numbers of a list such as `3-20`, or only one of them.
  let parts = text.split('-').mapIt(it.strip)
  if parts.len > 2 or not parts.allIt(it.len in 1 .. 9 and it.allCharsInSet(Digits)): return
  let numbers = parts[0].parseInt .. parts[^1].parseInt
  if numbers.a >= 1 and numbers.a <= numbers.b and numbers.b <= most: some(numbers)
  else: none(Slice[int])

proc deleteSeveral(editor: Editor; list: var RecordList) =
  ## Ask for the numbers of the first and the last one.
  const mostLetters = 15
  if list.rows.len == 0: return
  let typed = editor.display.askForText(TextRequest(
    title: tr"Delete Several", mostLetters: mostLetters,
    prompt: tr"The numbers of the first and the last one, such as 3-20"))
  if typed.get("").strip == "": return
  let numbers = typed.get.readRange(list.rows.len)
  if numbers.isNone:
    editor.tell(tr"Not Possible", tr("The list has the numbers from 1 to {most}.",
                                     most = list.rows.len))
    return
  let rows = list.rows[numbers.get.a - 1 .. numbers.get.b - 1]
  if editor.delete(list.kind, rows): list.rows = list.rows.without(rows)

proc editRecords(editor: Editor; kind: DatabaseKind) =
  ## Let the player find records and change them.
  let words = editor.askForWords(kind)
  if words.isNone: return
  var list = editor.search(kind, words.get)
  while true:
    let number = editor.ask(list)
    case number
    of doneTarget: return
    of cornerTarget: editor.addRecord(list)
    of deleteTarget: editor.deleteSeveral(list)
    of fieldsTarget:
      editor.chooseColumns(kind)
      list.sortedBy = none(int)
    elif number >= firstValueTarget:
      let (place, column) = number.placeOfValue
      let (row, field) = (list.rowAt(place), editor.columns[kind][column])
      let value = editor.askForValue(kind, row, field)
      if value.isSome: editor.draft.change(kind, row, field, value.get)
    else:
      let row = list.rowAt(number - firstRowTarget)
      if not editor.editRecord(kind, row): list.rows = list.rows.without(@[row])

# --- Statistics ---
# Tables about what is in the database.

type StatisticsTable = object
  heads: seq[string] ## of the columns behind the names
  rows: seq[StatisticsRow]

const
  mostAbility = 200
  abilityRanges = [190 .. 199, 180 .. 189, 160 .. 179, 140 .. 159, 120 .. 139, 100 .. 119,
                   80 .. 99, 40 .. 79, 1 .. 39]

func describe(average: Option[float]): string =
  if average.isSome: average.get.formatFloat(ffDecimal, 1) else: "-"

func countAll(draft: DatabaseDraft): StatisticsTable =
  ## How large the database is.
  let countries = draft.countByCountry
  let abilities = draft.readNumbers(playerRecords, abilityField)
  func row(name: string; number: int): StatisticsRow = (name, @[number.groupDigits])
  result = StatisticsTable(heads: @[""], rows: @[
    row(tr"Countries", countries.len),
    row(tr"Clubs", countries.mapIt(it.clubs).sum),
    row(tr"Players", draft.files[playerRecords].len),
    row(tr"Players at other clubs or none", draft.countElsewhere(playerRecords)),
    row(tr"Players whose ability is known", abilities.countIt(it > 0)),
    (tr"Their average ability", @[abilities.average.describe]),
    row(tr"Managers", draft.files[managerRecords].len),
    row(tr"Managers at other clubs or none", draft.countElsewhere(managerRecords))])

func countAbilities(draft: DatabaseDraft): StatisticsTable =
  ## How many players are how good, and can become how good.
  let columns = [abilityField, potentialField].mapIt(draft.readNumbers(playerRecords, it))
  func row(name: string; numbers: Slice[int]): StatisticsRow =
    (name, columns.mapIt(it.countIt(it in numbers).groupDigits))
  result = StatisticsTable(heads: @[tr"Ability", tr"Potential"])
  result.rows.add row(tr("{number} or more", number = mostAbility), mostAbility .. int.high)
  for numbers in abilityRanges:
    result.rows.add row(tr("{least} to {most}", least = numbers.a, most = numbers.b), numbers)
  result.rows.add row(tr"0: unknown", 0 .. 0)
  result.rows.add row(tr"-1: great talent", notSet .. notSet)

func countSkills(draft: DatabaseDraft): StatisticsTable =
  ## How good players are at each thing.
  result = StatisticsTable(heads: @[tr"Known", tr"Average", tr("At {number}", number = skills.b)])
  for skill in draft.listSkills:
    let numbers = draft.readNumbers(playerRecords, skill)
    result.rows.add (skill, @[numbers.countIt(it > 0).groupDigits, numbers.average.describe,
                              $numbers.count(skills.b)])

func countCountries(draft: DatabaseDraft): StatisticsTable =
  ## Who belongs to which country, and the average ability of its players.
  result = StatisticsTable(heads: @[tr"Clubs", tr"Players", tr"Managers", tr"Ability"])
  for country in draft.countByCountry:
    let numbers = [country.clubs, country.players, country.managers].mapIt(it.groupDigits)
    result.rows.add (country.name, numbers & country.averageAbility.describe)

func count(draft: DatabaseDraft; topic: StatisticsTopic): StatisticsTable =
  case topic
  of overviewTopic: draft.countAll
  of abilityTopic: draft.countAbilities
  of skillTopic: draft.countSkills
  of countryTopic: draft.countCountries

proc showStatistics(editor: Editor) =
  ## Show the tables until the player goes back.
  var number = firstTopicTarget
  while number != doneTarget:
    let topic = StatisticsTopic(number - firstTopicTarget)
    let table = editor.draft.count(topic)
    var pages = Pages(shown: 1, count: table.rows.len.countPages)
    while true:
      editor.display.show(statisticsPage(editor.display.lettering, topic, table.heads,
                                         pages.rowsOn(table.rows, rowsPerPage), pages))
      number = editor.display.ask
      if not pages.turn(editor.display, number): break

# --- Duplicates ---
# A database can be changed itself, or a duplicate of it, so that the original stays as it is.

proc suggestName(library: Library; original: Collection): string =
  ## Such as `1997-98 edited`, or `1997-98 edited 2` if that is there already. It is not called
  ## official any more.
  let name = original.findKnownName.get(original.name) & " " &
    tr("edited", context = "the name of a database")
  result = name
  var number = 1
  while library.hasCollection(databaseData, result):
    inc number
    result = name & " " & $number

proc duplicate(editor: Editor): bool =
  ## Go on with a duplicate that the player gives a name. False if they give up.
  let (library, original) = (editor.library, editor.database)
  result = false
  while true:
    let name = editor.display.askForName(library, tr"Duplicate Database",
      library.suggestName(original), {databaseData}, before = original.name)
    if name.isNone: return
    if cmpIgnoreCase(name.get, original.name) != 0:
      try: editor.database = library.duplicate(original, name.get)
      except IOError, OSError:
        editor.tellNotSaved
        return
      return true
    editor.tell(tr"Not Possible", tr("The duplicate needs another name than <{name}>.",
                                     name = original.name))

proc prepare(editor: Editor; wantsDuplicate: bool): bool =
  ## Make a duplicate if the player wants one. If they do not, but the database is an original that
  ## is there only once, ask them again. False if they give up.
  if wantsDuplicate: return editor.duplicate
  let database = editor.database
  if not editor.library.isOnlyOriginal(database): return true
  let answer = editor.display.confirmOrLeave(Message(
    heading: title(), title: tr"Original Database", expectsYes: true,
    text: tr("<{name}> is your only copy of the original database.", name = database.shownName) &
          " >" & tr"Do you want to edit a duplicate of it instead ?"))
  answer.isSome and (not answer.get or editor.duplicate)

# --- The editor ---

proc save(editor: Editor) =
  ## Keep the changes, unless the player is sure that they do not want them.
  let database = editor.database
  let files = openOfficial(database.folder)
  while editor.draft.isChanged:
    if editor.display.confirm(Message(heading: title(), title: tr"Save Changes", expectsYes: true,
        text: tr("New games with the database <{name}> will have your changes. Your saved games " &
                 "stay as they are.", name = database.shownName) & " >" & tr"Save your changes ?")):
      try: editor.library.keep(database.name, editor.draft, files, files.readSeason)
      except IOError, OSError: editor.tellNotSaved
    elif editor.display.confirm(Message(heading: title(), isLine: true,
        text: tr"Your changes will be lost forever. Proceed ?")): return

proc open(editor: Editor): bool =
  ## Read the database. False if it is damaged, which the player is told.
  let folder = editor.database.folder
  try: editor.draft = openDraft(openOfficial(folder))
  except DatabaseError as error:
    editor.display.tell(error[].tellUnreadable(title(), folder.readable))
    return false
  for kind, columns in editor.columns.mpairs: columns = editor.draft.usualFields(kind)
  true

proc edit(editor: Editor) =
  ## Let the player change teams, players and managers until they are done.
  while true:
    editor.display.show(databaseMenu(editor.display.lettering, editor.database.shownName,
                                     toSeq(DatabaseKind).mapIt(it.trName)))
    let number = editor.display.ask
    case number
    of doneTarget: break
    of statisticsTarget: editor.showStatistics
    else: editor.editRecords(DatabaseKind(number))
  editor.save

proc editDatabases*(display: Display; library: Library) =
  ## Let the player choose databases that they have imported, and change them or duplicates of them,
  ## until they are done.
  while true:
    let databases = library.listDatabases
    let button = tr"Duplicate"
    var view = databases.viewOf(title(), tr(
      "Choose the name of a database to edit it, or <{button}> to edit a copy.", button = button))
    view.rowButton = button
    let picked = display.pickOrPress(view)
    if picked.isNone: return
    let editor = Editor(display: display, library: library, database: databases[picked.get.row])
    if editor.open and editor.prepare(wantsDuplicate = picked.get.isButton): editor.edit
