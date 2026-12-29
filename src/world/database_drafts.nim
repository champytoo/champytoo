## A database that the player changes, before it is saved.

import std/[algorithm, options, sequtils, sets, strutils, unicode]
import ../io/[database_fields, databases, game_files, official_databases]
import ../sim/start/[entries, team_intake]
import game_library

export database_fields, databases

type
  DatabaseDraft* = ref object
    files*: array[DatabaseKind, Database]
    isChanged*: bool
  RecordNote* = object
    ## What a list says of a record.
    name*, country*, club*: string ## of a team, `club` is its division

const
  fileNames: array[DatabaseKind, string] = databaseFiles

proc openDraft*(readOfficial: ReadOfficial): DatabaseDraft =
  ## Everything in the files of a game. Raises a `DatabaseError` if one of them cannot be read.
  result = DatabaseDraft()
  for kind, file in fileNames: result.files[kind] = readOfficial(file).readAnyDatabase

func describe*(draft: DatabaseDraft; kind: DatabaseKind; row: int): RecordNote =
  template database: untyped = draft.files[kind]
  if kind == teamRecords:
    RecordNote(name: database.text(row, "UK Long Name"), country: database.text(row, "Nation"),
               club: database.text(row, "Division"))
  else:
    let names = database.text(row, "First Name") & " " & database.text(row, "Second Name")
    RecordNote(name: strutils.strip(names), country: database.text(row, "Nation"),
               club: database.text(row, "Current Club"))

func search*(draft: DatabaseDraft; kind: DatabaseKind; text: string): seq[int] =
  ## The records with a text in the name, the country, or the club or division. Without a text these
  ## are all.
  result = @[]
  let wanted = unicode.toLower(text)
  for row in 0 ..< draft.files[kind].len:
    let note = draft.describe(kind, row)
    if wanted == "" or
        [note.name, note.country, note.club].anyIt(wanted in unicode.toLower(it)): result.add row

func listTexts(database: Database; field: string): HashSet[string] =
  ## Everything but nothing that is in a field.
  result = initHashSet[string]()
  for row in 0 ..< database.len: result.incl database.text(row, field)
  result.excl ""

func isCountry(draft: DatabaseDraft; row: int): bool =
  ## Is this team one of a country? Those have a continent where clubs have a country.
  continents.findWord(draft.files[teamRecords].text(row, "Nation")) >= 0

func listWords*(draft: DatabaseDraft; rule: FieldRule): seq[string] =
  ## What can be chosen for a field, if that is one of some words.
  template teams: untyped = draft.files[teamRecords]
  case rule.kind
  of oneOf: rule.words
  of anyDivision: sorted(toSeq(teams.listTexts("Division") + teams.listTexts("Last Division")))
  of anyCountry, countryOrContinent:
    let countries = toSeq(0 ..< teams.len).filterIt(draft.isCountry(it))
                                          .mapIt(teams.text(it, "UK Long Name")).sorted
    if rule.kind == anyCountry: countries else: @continents & countries
  of freeText, date, month, wholeNumber, anyClub: @[]

func replace(database: var Database; field, before, now: string) =
  for row in 0 ..< database.len:
    if database.text(row, field) == before: database.write(row, field, now)

func isNamed(draft: DatabaseDraft; name: string; isCountry: bool): bool =
  ## Does a team have this name, long or short?
  template teams: untyped = draft.files[teamRecords]
  for row in 0 ..< teams.len:
    if name in [teams.text(row, "UK Long Name"), teams.text(row, "UK Short Name")] and
        draft.isCountry(row) == isCountry: return true
  false

func renameTeam(draft: DatabaseDraft; before, now: string; isCountry: bool) =
  ## Let everybody who belongs to a team belong to it under its new name.
  if before == "" or now == "" or draft.isNamed(before, isCountry): return
  for kind in [playerRecords, managerRecords]:
    if isCountry: draft.files[kind].replace("Nation", before, now)
    else: draft.files[kind].replace("Current Club", before, now)
  if isCountry:
    draft.files[teamRecords].replace("Nation", before, now)
    draft.files[managerRecords].replace("National Job", before, now)
  else: draft.files[managerRecords].replace("Favoured Club", before, now)

func change*(draft: DatabaseDraft; kind: DatabaseKind; row: int; field, text: string) =
  ## Write into a field what is valid there. Raises a `ValueError` if the game does not have the
  ## letters for it.
  let before = draft.files[kind].show(row, field)
  draft.files[kind].fill(row, field, text)
  draft.isChanged = true
  if kind == teamRecords and field in ["UK Long Name", "Long Name", "UK Short Name", "Short Name"]:
    draft.renameTeam(before, text, draft.isCountry(row))

func add*(draft: DatabaseDraft; kind: DatabaseKind; name: string): int =
  ## A new record with only a name. Raises a `ValueError` as before.
  result = draft.files[kind].add
  draft.files[kind].write(result, if kind == teamRecords: "UK Long Name" else: "Second Name", name)
  draft.isChanged = true

func delete*(draft: DatabaseDraft; kind: DatabaseKind; row: int) =
  draft.files[kind].delete(row)
  draft.isChanged = true

func moveClubs*(draft: DatabaseDraft): seq[MovedClub] =
  ## Let each division have as many clubs as a game needs, and tell which ones have moved.
  var teams = draft.files[teamRecords].readTeams
  result = teams.moveClubs
  for club in result: draft.files[teamRecords].write(club.entry, "Division", club.after)

func guessSeason*(draft: DatabaseDraft): int = draft.files[playerRecords].guessSeason
  ## In which year a season begins by these files.

func listFiles(draft: DatabaseDraft): seq[DataFile] =
  result = @[]
  for kind, file in fileNames: result.add (file, draft.files[kind].contents)

proc findDatabase*(library: Library; draft: DatabaseDraft): Option[string] =
  ## What it is called, if it was brought in before and has not been changed since.
  library.findDatabase(draft.listFiles)

proc keep*(library: Library; name: string; draft: DatabaseDraft; readOfficial: ReadOfficial;
           season: DatabaseSeason) =
  ## Put a database into the library, with all else that belongs to it. That comes from
  ## `readOfficial`, as the draft did. Raises an `IOError` or an `OSError` if that is not possible.
  var files = draft.listFiles
  files.add (seasonFile, season.toSeasonFile)
  for file in [careerFile, olderCareerFile, extraNamesFile, oldHallFile]:
    files.add (file, readOfficial(file))
  library.keepDatabase(name, files)
  draft.isChanged = false
