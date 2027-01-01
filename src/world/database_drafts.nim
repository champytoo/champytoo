## A database that the player changes, before it is saved.

import std/[algorithm, math, options, sequtils, sets, strutils, unicode]
import ../io/[database_fields, databases, game_files, official_databases]
import ../sim/[calendar, name_book]
import ../sim/start/[entries, team_intake]
import game_library

export database_fields, databases

type
  DatabaseDraft* = ref object
    files*: array[DatabaseKind, Database]
    isChanged*: bool

const
  fileNames: array[DatabaseKind, string] = databaseFiles
  nameFields: array[DatabaseKind, string] = ["UK Long Name", "Second Name", "Second Name"]
  usualColumns: array[DatabaseKind, array[2, string]] = [
    ["Nation", "Division"], ["Nation", "Current Club"], ["Nation", "Current Club"]]
  placeFields: array[DatabaseKind, seq[string]] = [
    @["UK Long Name", "UK Short Name", "Nation", "Region"], @["Nation", "Current Club"],
    @["Nation", "National Job"]] ## with the name of a country, or of the club for those without one

proc openDraft*(readOfficial: ReadOfficial): DatabaseDraft =
  ## Everything in the files of a game. Raises a `DatabaseError` if one of them cannot be read.
  result = DatabaseDraft()
  for kind, file in fileNames: result.files[kind] = readOfficial(file).readAnyDatabase

func nameOf*(draft: DatabaseDraft; kind: DatabaseKind; row: int): string =
  ## What a record is called.
  template database: untyped = draft.files[kind]
  result = database.text(row, nameFields[kind])
  if kind != teamRecords: result = strutils.strip(database.text(row, "First Name") & " " & result)

func nameField*(draft: DatabaseDraft; kind: DatabaseKind): string =
  ## The field with the name of a team, or with the family name.
  draft.files[kind].nameInFile(nameFields[kind])

func usualFields*(draft: DatabaseDraft; kind: DatabaseKind): seq[string] =
  ## What a list shows of a record behind its name, until the player chooses other fields.
  usualColumns[kind].mapIt(draft.files[kind].nameInFile(it))

# --- Lists of records ---
# Which records a list shows, and in which order.

func search*(draft: DatabaseDraft; kind: DatabaseKind; text: string): seq[int] =
  ## The records with a text in their name or in any field. Without a text these are all.
  template database: untyped = draft.files[kind]
  if text == "": return toSeq(0 ..< database.len)
  let wanted = unicode.toLower(text)
  let fields = database.listFields.filterIt(database.isText(it))
  result = @[]
  for row in 0 ..< database.len:
    if wanted in unicode.toLower(draft.nameOf(kind, row)) or
        fields.anyIt(wanted in unicode.toLower(database.text(row, it))): result.add row

func sort*(draft: DatabaseDraft; kind: DatabaseKind; rows: var seq[int]; field: string;
           fromHighest: bool) =
  ## Sort records by a field. Those with the same in it stay in the order that they had, so that one
  ## can sort by several fields one after the other. People with the same family name follow each
  ## other by their first names.
  template database: untyped = draft.files[kind]
  let isNumber = not database.isText(field)
  let rule = database.ruleOf(kind, field)
  func keyOf(row: int): tuple[number: int; text: string] =
    if isNumber: return (database.number(row, field).get(notSet), "")
    let text = database.text(row, field)
    case rule.kind
    of date:
      let day = text.toDate.get(Date())
      (400 * day.year + 32 * day.month + day.day, "") # any number that grows from day to day
    of month:
      let month = text.toMonth.get(Month())
      (12 * month.year + month.month, "")
    of freeText, wholeNumber, oneOf, anyDivision, anyCountry, anyClub, countryOrContinent:
      let hasFirst = kind != teamRecords and field == draft.nameField(kind)
      (0, unicode.toLower(if hasFirst: text & " " & database.text(row, "First Name") else: text))
  var keys = rows.mapIt((key: it.keyOf, row: it))
  keys.sort(proc (one, other: auto): int = cmp(one.key, other.key),
            if fromHighest: Descending else: Ascending)
  rows = keys.mapIt(it.row)

func without*(rows, deleted: seq[int]): seq[int] =
  ## What is left of a list when some records have been deleted: the ones behind them move up.
  let gone = deleted.sorted
  result = @[]
  for row in rows:
    let before = gone.lowerBound(row)
    if before == gone.len or gone[before] != row: result.add row - before

# --- Changes ---
# What the player can do with the records, and what follows from it.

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
  if kind == teamRecords and field in teamNameFields:
    draft.renameTeam(before, text, draft.isCountry(row))

func add*(draft: DatabaseDraft; kind: DatabaseKind; name: string): int =
  ## A new record with only a name. Raises a `ValueError` as before.
  result = draft.files[kind].add
  draft.files[kind].write(result, nameFields[kind], name)
  draft.isChanged = true

func delete*(draft: DatabaseDraft; kind: DatabaseKind; rows: varargs[int]) =
  draft.files[kind].delete(rows)
  draft.isChanged = true

func translate(draft: DatabaseDraft) =
  ## Use the English names of countries in an older database, by which the rules know them. Those of
  ## 1997/98 have them in any language.
  for kind, fields in placeFields:
    template database: untyped = draft.files[kind]
    if not database.isOlder: continue
    for field in fields:
      for row in 0 ..< database.len:
        let (before, name) = (database.text(row, field), database.text(row, field).inEnglish)
        if name != before and name.len <= database.mostLetters(field):
          database.write(row, field, name)

func moveClubs(draft: DatabaseDraft): seq[MovedClub] =
  ## Let each division have as many clubs as a game needs, and tell which ones have moved.
  var teams = draft.files[teamRecords].readTeams
  result = teams.moveClubs
  for club in result: draft.files[teamRecords].write(club.entry, "Division", club.after)

func mend*(draft: DatabaseDraft): seq[MovedClub] =
  ## Change what the rules cannot use, and tell which clubs are in another division then.
  draft.translate
  draft.moveClubs

func guessSeason*(draft: DatabaseDraft): int = draft.files[playerRecords].guessSeason
  ## In which year a season begins by these files.

func officialSeason*(draft: DatabaseDraft): DatabaseSeason =
  ## The one that a database of Championship Manager itself is for.
  let year = draft.files[playerRecords].findOlderYear.get(usualSeason.first)
  DatabaseSeason(first: year, inFiles: year)

# --- Statistics ---
# What is in the files, in numbers.

type CountryCount* = object
  ## Who belongs to a country.
  name*: string
  clubs*, players*, managers*: int
  averageAbility*: Option[float] ## of its players

func listSkills*(draft: DatabaseDraft): seq[string] =
  ## The fields for what a player is good at, from 0 to 20.
  template players: untyped = draft.files[playerRecords]
  result = @[]
  for field in players.listFields:
    let rule = players.ruleOf(playerRecords, field)
    if rule.kind == wholeNumber and rule.numbers == skills: result.add field

func readNumbers*(draft: DatabaseDraft; kind: DatabaseKind; field: string): seq[int] =
  ## What all records have in a field.
  template database: untyped = draft.files[kind]
  toSeq(0 ..< database.len).mapIt(database.number(it, field).get(notSet))

func average*(numbers: seq[int]): Option[float] =
  ## The average of those that are known. The others are 0 or less.
  let known = numbers.filterIt(it > 0)
  if known.len == 0: none(float) else: some(known.sum / known.len)

func countElsewhere*(draft: DatabaseDraft; kind: DatabaseKind): int =
  ## How many people have no club, or one that the database does not have.
  template database: untyped = draft.files[kind]
  toSeq(0 ..< database.len).mapIt(database.text(it, "Current Club"))
                           .countIt(it == "" or standIns.findWord(it) >= 0)

func countByCountry*(draft: DatabaseDraft): seq[CountryCount] =
  ## All countries that have somebody, those with the most players first. As in a game, a record can
  ## have any name of a country, or how one begins.
  template teams: untyped = draft.files[teamRecords]
  result = @[]
  var names: NameBook
  for row in 0 ..< teams.len:
    if not draft.isCountry(row): continue
    for field in ["UK Long Name", "UK Short Name"]:
      discard names.share(teams.text(row, field), nations, result.len)
    result.add CountryCount(name: teams.text(row, "UK Long Name"))
  names.addOtherNames
  let countries = names.index(nations)
  var abilities = newSeq[seq[int]](result.len)
  template count(kind: DatabaseKind; part: untyped) =
    for row in 0 ..< draft.files[kind].len:
      let country = countries.find(draft.files[kind].text(row, "Nation"))
      if country.isSome: inc result[country.get].part
  count(teamRecords, clubs)
  count(playerRecords, players)
  count(managerRecords, managers)
  for row, ability in draft.readNumbers(playerRecords, abilityField):
    let country = countries.find(draft.files[playerRecords].text(row, "Nation"))
    if country.isSome: abilities[country.get].add ability
  for i, country in result.mpairs: country.averageAbility = abilities[i].average
  result.keepItIf(it.clubs + it.players + it.managers > 0)
  result.sort(proc (one, other: CountryCount): int =
    result = cmp(other.players, one.players)
    if result == 0: result = cmp(one.name, other.name))

# --- Keeping ---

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
  for file in furtherFiles: files.add (file, readOfficial(file))
  library.keepDatabase(name, files)
  draft.isChanged = false
