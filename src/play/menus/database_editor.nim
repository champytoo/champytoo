## Let the player change the database that new games are made from.

import std/[options, os, sequtils, strutils, tables]
import ../../io/[database_words, official_files, texts]
import ../../ui/[bars, database_faults, database_pages, display, languages, list_pages, page,
                 start_menu]
import ../../world/[database_drafts, game_store]
import ../typing
import game_shelf

type Editor = object
  display: Display
  draft: DatabaseDraft

const
  mostNameLetters = 30
  colorsOfWords = colorWords.toTable

func title(): string = editItem.trName

proc tell(editor: Editor; heading, text: string) =
  editor.display.tell(Message(heading: title(), title: heading, text: text))

proc turn(pages: var Pages; number: int): bool =
  ## Go to another page of a list, if this is one of the buttons for that.
  result = number in [previousTarget, nextTarget]
  if number == previousTarget: pages.shown = max(pages.shown - 1, 1)
  elif number == nextTarget: pages.shown = min(pages.shown + 1, pages.count)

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
    if pages.turn(number): continue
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
    if pages.turn(number): continue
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

proc typeValue(editor: Editor; database: Database; field, before: string;
               rule: FieldRule): Option[string] =
  ## A text or a number that the field can have; none if the player gives up.
  let most = if database.isText(field): min(database.mostLetters(field), mostNameLetters)
             else: ($database.mostNumber(field)).len
  var text = before
  result = none(string)
  while true:
    let typed = editor.display.askForText(TextRequest(title: field, prompt: rule.whatToType,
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
  of freeText, date, month: editor.typeValue(database, field, before, rule)
  of wholeNumber:
    if rule.numbers.len > 4: editor.typeValue(database, field, before, rule)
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
      rows.add FieldRow(name: field, value: value, color: if field in colorFields: value.colorOf
                                                          else: none(PaletteColor))
    editor.display.show(recordPage(editor.display.lettering, kind.trName,
                                   editor.draft.describe(kind, row).name, rows, pages))
    let number = editor.display.ask
    if pages.turn(number): continue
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
  if editor.draft.files[kind].len == mostRecords:
    editor.tell(tr"No Room", tr"The database cannot have more of them.")
    return
  let rule = FieldRule(kind: freeText)
  let field = if kind == teamRecords: "UK Long Name" else: "Second Name"
  let name = editor.typeValue(editor.draft.files[kind], field, "", rule).get("")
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

proc save(editor: Editor; shelf: GameShelf) =
  ## Keep the changes if the player wants that, for the games that begin from now on. The files that
  ## the player came with stay as they are.
  let folder = shelf.store.databaseFolder
  if not editor.display.confirm(Message(heading: title(), title: tr"Keep the Changes ?",
      text: tr("New games will be made from the changed database. It is kept in <{folder}>. The " &
               "files that you had before stay as they are.", folder = folder.readable))): return
  if folder != shelf.folder and fileExists(folder / teamFile.toUpperAscii) and
      not editor.display.confirm(Message(heading: title(), isLine: true,
        text: tr"The database that you changed before will be lost. Proceed ?")): return
  try:
    editor.draft.save(folder, shelf.folder)
    shelf.changeFolder(folder)
  except IOError, OSError:
    editor.tell(tr"Not Saved", tr("The files cannot be written to <{folder}>.",
                                  folder = folder.readable))

proc editDatabase*(display: Display; shelf: GameShelf) =
  ## Let the player change teams, players and managers until they are done.
  var editor = Editor(display: display)
  try: editor.draft = openDraft(openOfficial(shelf.folder))
  except DatabaseError as error:
    editor.tell(tr"Mistakes in the Database",
                tr("The files in <{folder}> cannot be read: {reason}.",
                   folder = shelf.folder.readable, reason = error[].describe))
    return
  while true:
    display.show(databaseMenu(display.lettering, toSeq(DatabaseKind).mapIt(it.trName)))
    let number = display.ask
    if number == doneTarget: break
    editor.editRecords(DatabaseKind(number))
  if editor.draft.isChanged: editor.save(shelf)
