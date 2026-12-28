## Let the player change the database that new games are made from.

import std/[options, os, sequtils, strutils, tables]
import ../../io/[database_words, official_files, texts]
import ../../ui/[bars, database_pages, display, list_pages, page]
import ../../world/[database_drafts, game_store]
import ../typing
import game_shelf

type Editor = object
  display: Display
  draft: DatabaseDraft

const
  title = $editItem
  mostNameLetters = 30
  recordNames: array[DatabaseKind, string] = ["Team", "Player", "Manager"]
  colorsOfWords = colorWords.toTable

proc tell(editor: Editor; heading, text: string) =
  editor.display.tell(Message(heading: title, title: heading, text: text))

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
  editor.display.askForText(TextRequest(title: "Search " & $kind, mostLetters: mostNameLetters,
    prompt: "Part of a name, a country, a club or a division. Nothing finds all"))

proc chooseRecord(editor: Editor; kind: DatabaseKind; words, corner: string;
                  pages: var Pages): Option[int] =
  ## A record out of those with some words; -1 for the button in the corner, none to go back.
  let found = editor.draft.search(kind, words)
  pages.count = found.len.countPages
  pages.shown = min(pages.shown, pages.count)
  let subtitle = if words == "": "All " & $kind else: "Search: " & words
  while true:
    let shown = pages.rowsOn(found, rowsPerPage)
    let rows = shown.mapIt(editor.draft.describe(kind, it).toRow)
    editor.display.show(recordsPage(editor.display.lettering, $kind, subtitle, corner, rows, pages))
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
  let row = editor.chooseRecord(teamRecords, words.get, noneText, pages)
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
    editor.display.show(wordsPage(editor.display.lettering, title, field, rows, pages))
    let number = editor.display.ask
    if pages.turn(number): continue
    case number
    of doneTarget: return none(string)
    of cornerTarget: return some("")
    else: return some(shown[number - firstRowTarget])

proc typeValue(editor: Editor; database: Database; field, before: string;
               rule: FieldRule): Option[string] =
  ## A text or a number that the field can have; none if the player gives up.
  let most = if database.isText(field): min(database.mostLetters(field), mostNameLetters)
             else: ($database.mostNumber(field)).len
  var text = before
  result = none(string)
  while true:
    let typed = editor.display.askForText(TextRequest(title: field, prompt: rule.describe,
                                                      mostLetters: most, text: text))
    if typed.isNone: return
    text = typed.get.strip
    if rule.isValid(text) and text.canEncode: return some(text)
    let reason = if text.canEncode: rule.describe else: "The database has no room for these letters"
    editor.tell("Not Possible", "<" & text & "> cannot be here. >" & reason & ".")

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
  result = editor.display.confirm(Message(heading: title, title: "Delete " & recordNames[kind],
                                          text: "Delete <" & name & "> ?", isLine: true))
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
    editor.display.show(recordPage(editor.display.lettering, $kind,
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
    editor.tell("No Room", "The database cannot have more of them.")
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
    let row = editor.chooseRecord(kind, words.get, addText, pages)
    if row.isNone: return
    if row.get < 0: editor.addRecord(kind) else: editor.editRecord(kind, row.get)

proc save(editor: Editor; shelf: GameShelf) =
  ## Keep the changes if the player wants that, for the games that begin from now on. The files that
  ## the player came with stay as they are.
  let folder = shelf.store.databaseFolder
  if not editor.display.confirm(Message(heading: title, title: "Keep the Changes ?",
      text: "New games will be made from the changed database. It is kept in <" & folder.readable &
        ">. The files that you had before stay as they are.")): return
  if folder != shelf.folder and fileExists(folder / teamFile.toUpperAscii) and
      not editor.display.confirm(Message(heading: title, isLine: true,
        text: "The database that you changed before will be lost. Proceed ?")): return
  try:
    editor.draft.save(folder, shelf.folder)
    shelf.changeFolder(folder)
  except IOError, OSError:
    editor.tell("Not Saved", "The files cannot be written to <" & folder.readable & ">.")

proc editDatabase*(display: Display; shelf: GameShelf) =
  ## Let the player change teams, players and managers until they are done.
  var editor = Editor(display: display)
  try: editor.draft = openDraft(openOfficial(shelf.folder))
  except DatabaseError as error:
    editor.tell("Mistakes in the Database", "The files in <" & shelf.folder.readable &
      "> cannot be read: " & error.msg & ".")
    return
  while true:
    display.show(databaseMenu(display.lettering, toSeq(DatabaseKind).mapIt($it)))
    let number = display.ask
    if number == doneTarget: break
    editor.editRecords(DatabaseKind(number))
  if editor.draft.isChanged: editor.save(shelf)
