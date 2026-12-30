## Let the player change the database that new games are made from, and see what is in it.

import std/[math, options, sequtils, strutils, tables]
import ../../io/[database_fields, databases, game_files, texts]
import ../../ui/[database_pages, display, languages, list_pages, menus, page, page_parts, wording]
import ../../world/[database_drafts, game_library]
import data_import, menus

type Editor = object
  display: Display
  draft: DatabaseDraft

const
  mostNameLetters = 30
  colorsOfWords = colorWords.toTable

func title(): string = editItem.trName

proc tell(editor: Editor; heading, text: string) =
  editor.display.tell(Message(heading: title(), title: heading, text: text))

func rowsOn[T](pages: Pages; rows: seq[T]; perPage: int): seq[T] =
  rows[pages.rowsShown(rows.len, perPage)]

func toRow(note: RecordNote): RecordRow =
  RecordRow(name: note.name, country: note.country, club: note.club)

func colorOf(word: string): Option[PaletteColor] =
  if word in colorsOfWords: some(PaletteColor(colorsOfWords[word])) else: none(PaletteColor)

proc askForWords(editor: Editor; kind: DatabaseKind): Option[string] =
  ## What to search for.
  let title = case kind
              of teamRecords: tr"Search Teams"
              of playerRecords: tr"Search Players"
              of managerRecords: tr"Search Managers"
  editor.display.askForText(TextRequest(title: title, mostLetters: mostNameLetters,
    prompt: tr"Part of a name, a country, a club or a division. Nothing finds all"))

func describeSearch(kind: DatabaseKind; words: string): string =
  if words != "": return tr("Search: {words}", words = words)
  case kind
  of teamRecords: tr"All Teams"
  of playerRecords: tr"All Players"
  of managerRecords: tr"All Managers"

proc chooseRecord(editor: Editor; kind: DatabaseKind; words, corner: string;
                  pages: var Pages): Option[int] =
  ## A record out of those with some words; -1 for the button in the corner, none to go back.
  let found = editor.draft.search(kind, words)
  pages.count = found.len.countPages
  pages.shown = min(pages.shown, pages.count)
  while true:
    let shown = pages.rowsOn(found, rowsPerPage)
    let rows = shown.mapIt(editor.draft.describe(kind, it).toRow)
    editor.display.show(recordsPage(editor.display.lettering, kind.trName,
                                    kind.describeSearch(words), corner, rows, pages))
    let number = editor.display.ask
    if pages.turn(editor.display, number): continue
    case number
    of doneTarget: return none(int)
    of cornerTarget: return some(-1)
    else: return some(shown[number - firstRowTarget])

proc chooseClub(editor: Editor): Option[string] =
  ## The name of a club, "" for none, or nothing if the player gives up.
  let words = editor.askForWords(teamRecords)
  if words.isNone: return none(string)
  var pages = Pages(shown: 1)
  let row = editor.chooseRecord(teamRecords, words.get, tr("None", context = "no club"), pages)
  if row.isNone: none(string)
  elif row.get < 0: some("")
  else: some(editor.draft.describe(teamRecords, row.get).name)

proc chooseWord(editor: Editor; field: string; words: seq[string]): Option[string] =
  ## The same for a field with only a few possibilities.
  var pages = Pages(shown: 1, count: words.len.countPages(wordsPerPage))
  while true:
    let shown = pages.rowsOn(words, wordsPerPage)
    let rows = shown.mapIt(WordRow(text: it, color: if field in colorFields: it.colorOf
                                                    else: none(PaletteColor)))
    editor.display.show(wordsPage(editor.display.lettering, title(), field, rows, pages))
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
      return tr("How good he can become. If it is 0, each new game draws one that fits his club " &
                "and his country. -1 stands for a great talent. In each new game, every third " &
                "player gets another potential than here.")
    of bigOccasionField:
      return tr"If it is 0, each new game draws one. Every other player gets another one than here."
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
  let most = if database.isText(field): min(database.mostLetters(field), mostNameLetters)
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
  ## What a field is to have from now on. One with two or three numbers goes on to the next.
  template database: untyped = editor.draft.files[kind]
  let rule = database.ruleOf(kind, field)
  let before = database.show(row, field)
  case rule.kind
  of anyClub: editor.chooseClub
  of oneOf, anyDivision, anyCountry, countryOrContinent:
    editor.chooseWord(field, editor.draft.listWords(rule))
  of freeText, date, month: editor.typeValue(kind, field, before, rule)
  of wholeNumber:
    if rule.numbers.len > 4: editor.typeValue(kind, field, before, rule)
    else:
      let next = before.parseInt + 1
      some($(if next in rule.numbers: next else: rule.numbers.a))

proc delete(editor: Editor; kind: DatabaseKind; row: int): bool =
  ## Take a record out, if the player is sure.
  let name = editor.draft.describe(kind, row).name
  let question = case kind
                 of teamRecords: tr"Delete Team"
                 of playerRecords: tr"Delete Player"
                 of managerRecords: tr"Delete Manager"
  result = editor.display.confirm(Message(heading: title(), title: question, isLine: true,
                                          text: tr("Delete <{name}> ?", name = name)))
  if result: editor.draft.delete(kind, row)

proc editRecord(editor: Editor; kind: DatabaseKind; row: int) =
  ## Show one record until the player goes back or deletes it.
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
                                   editor.draft.describe(kind, row).name, rows, pages))
    let number = editor.display.ask
    if pages.turn(editor.display, number): continue
    case number
    of doneTarget: return
    of cornerTarget:
      if editor.delete(kind, row): return
    else:
      let field = shown[number - firstRowTarget]
      let value = editor.askForValue(kind, row, field)
      if value.isSome: editor.draft.change(kind, row, field, value.get)

proc addRecord(editor: Editor; kind: DatabaseKind) =
  ## Begin with a name, and let the player fill in the rest.
  let rule = FieldRule(kind: freeText)
  let field = if kind == teamRecords: "UK Long Name" else: "Second Name"
  let name = editor.typeValue(kind, field, "", rule).get("")
  if name != "": editor.editRecord(kind, editor.draft.add(kind, name))

proc editRecords(editor: Editor; kind: DatabaseKind) =
  ## Let the player find records and change them.
  let words = editor.askForWords(kind)
  if words.isNone: return
  var pages = Pages(shown: 1)
  while true:
    let row = editor.chooseRecord(kind, words.get, tr"Add", pages)
    if row.isNone: return
    if row.get < 0: editor.addRecord(kind) else: editor.editRecord(kind, row.get)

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

# --- The editor ---

func suggestName(name: string): string =
  ## What to call a database that was changed: the changes do not replace what the player has
  ## brought, unless they were made here too.
  let ending = " " & tr("edited", context = "the name of a database")
  if name.endsWith(ending): name else: name & ending

proc save(editor: Editor; library: Library; before: Collection) =
  ## Keep the changes if the player gives them a name.
  let files = openOfficial(before.folder)
  while editor.draft.isChanged:
    let name = editor.display.askForName(library, tr"Keep the Changes", before.name.suggestName,
                                         {databaseData}, note = tr(
        "The database that you began with stays as it is, unless you give the same name. Your " &
        "saved games stay as they are."))
    if name.isSome:
      try: library.keep(name.get, editor.draft, files, files.readSeason)
      except IOError, OSError:
        editor.tell(tr"Not Saved", tr("The files cannot be written to <{folder}>.",
                                      folder = library.mainFolder.readable))
        return
    elif editor.display.confirm(Message(heading: title(), isLine: true,
        text: tr"Your changes will be lost forever. Proceed ?")): return

proc editDatabase*(display: Display; library: Library; database: Collection) =
  ## Let the player change teams, players and managers until they are done.
  var editor = Editor(display: display)
  try: editor.draft = openDraft(openOfficial(database.folder))
  except DatabaseError as error:
    display.tell(error[].tellUnreadable(title(), database.folder.readable))
    return
  while true:
    display.show(databaseMenu(display.lettering, toSeq(DatabaseKind).mapIt(it.trName)))
    let number = display.ask
    case number
    of doneTarget: break
    of statisticsTarget: editor.showStatistics
    else: editor.editRecords(DatabaseKind(number))
  editor.save(library, database)
