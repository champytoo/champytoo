## Let the player bring databases, photos, comments and sounds into the program, and say which of
## the databases a new game is made from.

import std/[algorithm, options, os, sequtils, setutils, strutils]
import ../../io/[game_files, official_databases, texts]
import ../../sim/[games, players]
import ../../sim/competitions/official_competitions
import ../../sim/start/[entries, first_day, team_intake]
import ../../ui/[database_pages, display, languages, menus, names, wording]
import ../../world/[database_drafts, game_library, game_store]
import folder_search, game_shelf, menus

func title(): string = importDataItem.trName

# --- Databases ---

proc pickDatabase*(display: Display; library: Library; title: string): Option[Collection] =
  ## The only database, or the one that the player chooses; none if they give up, or if there is
  ## none.
  let databases = library.listDatabases
  if databases.len == 0: return none(Collection)
  if databases.len == 1: return some(databases[0])
  var view = PickView(title: title, subtitle: tr"Choose a Database", canCancel: true,
                      advice: tr"The first season of a game depends on the database.")
  for database in databases:
    view.rows.add PickRow(name: database.name, isMarked: true,
                          note: openOfficial(database.folder).readSeason.first.describeSeason)
  display.pick(view).map(proc (row: int): Collection = databases[row])

func nameSeason(year: int): string = $year & "-" & align($((year + 1) mod 100), 2, '0')
  ## Such as `1997-98`, which can also be the name of a folder.

func suggestName(draft: DatabaseDraft; season: DatabaseSeason): string =
  draft.files[playerRecords].findOlderYear.get(season.first).nameSeason

func describeStars(draft: DatabaseDraft; season: DatabaseSeason): string =
  ## How old the best known players are when the first season begins, so that the player can see
  ## whether it is the right one.
  const mostStars = 3
  let today = season.first.firstDay
  let stars = draft.files[playerRecords].readPlayers(season).mapIt(it.player)
    .sorted(proc (one, other: Player): int = cmp(other.reputation, one.reputation))
  var ages: seq[string]
  for player in stars[0 ..< min(mostStars, stars.len)]:
    ages.add tr("{name} is {age}", name = player.fullName, age = player.age(today))
  ages.joinNames

proc askForSeason(display: Display; draft: DatabaseDraft): Option[DatabaseSeason] =
  ## When a game begins, if the files are not for 1997. None if the player gives up.
  let inFiles = draft.guessSeason
  result = some(usualSeason)
  if inFiles == usualSeason.first: return
  var year = $inFiles
  while true:
    let typed = display.askForText(TextRequest(title: title(), mostLetters: 4, text: year,
      prompt: tr("The files say {year}. In which year does the first season begin ?",
                 year = inFiles)))
    if typed.isNone: return none(DatabaseSeason)
    year = typed.get.strip
    let first = try: year.parseInt except ValueError: 0
    if first notin possibleSeasons:
      display.tell(Message(heading: title(), title: tr"Not Possible",
        text: tr("A game can begin in any year from {first} to {last}.",
                 first = possibleSeasons.a, last = possibleSeasons.b)))
      continue
    let season = DatabaseSeason(first: first, inFiles: inFiles)
    if display.confirm(Message(heading: title(), title: first.describeSeason,
        text: tr("When the first season begins, {ages}.", ages = draft.describeStars(season)) &
              " >" & tr"Is that right ?")): return some(season)

proc tellMoves(display: Display; draft: DatabaseDraft; moves: seq[MovedClub]) =
  ## Which clubs have been put into other divisions.
  if moves.len == 0: return
  var view = PickView(title: title(), subtitle: tr"Moved Clubs",
    advice: tr"The divisions had other sizes than in 1997/98, so some clubs have moved.")
  for club in moves:
    view.rows.add PickRow(name: draft.describe(teamRecords, club.entry).name,
                          note: club.after.nameDivision)
  while display.pick(view).isSome: discard

# --- Import ---

type
  DataImport = ref object
    display: Display
    shelf: GameShelf
    found: FoundData ## in the folder whose page is shown
  NewDatabase = object
    ## One that has been read, before it is copied.
    draft: DatabaseDraft
    files: ReadOfficial
    season: DatabaseSeason
    moves: seq[MovedClub]

func kindsIn(found: FoundData): seq[DataKind] = toSeq(DataKind).filterIt(found[it] != "")

func nameImport(kind: DataKind): string =
  case kind
  of databaseData: tr"Import Database"
  of photoData: tr"Import Photos"
  of commentData: tr"Import Commentary Text"
  of soundData: tr"Import Sounds"

func describeMissing*(files: seq[string]): string =
  ## Which files a folder lacks for a new game.
  trCount(files.len, "There is no file {files} here.", "There are no files {files} here.",
          files = files.mapIt(it.toUpperAscii).joinNames)

proc describe(found: FoundData; folder: string): Finds =
  ## What the page of a folder says. If there is more than one thing, all can be taken at once.
  let kinds = found.kindsIn
  result = Finds(subtitle: tr"Choose a Folder")
  if kinds.len > 1: result.rows.add PickRow(name: tr"Import Everything", isMarked: true)
  for kind in kinds:
    result.rows.add PickRow(name: kind.nameImport, isMarked: true,
                            note: found[kind].lastPathPart.readable)
  let missing = openGameFiles(folder).missingFiles
  result.advice =
    if kinds.len > 0: tr"What you choose is copied into ChampyToo. These files stay as they are."
    elif missing.len < databaseFiles.len: missing.describeMissing
    else: tr"Look for a folder with a database, photos or sounds of Championship Manager."

proc readDatabase(task: DataImport): Option[NewDatabase] =
  ## Read a database, mend it, and ask when it begins. None if that is not possible, or if the
  ## player gives up.
  let folder = task.found[databaseData]
  var database = NewDatabase(files: openOfficial(folder))
  try:
    database.draft = openDraft(database.files)
    database.moves = database.draft.moveClubs
    let season = task.display.askForSeason(database.draft)
    if season.isNone: return none(NewDatabase)
    database.season = season.get
  except DatabaseError as error:
    task.display.tell(error[].tellUnreadable(title(), folder.readable))
    return none(NewDatabase)
  some(database)

proc mayReplace(display: Display; library: Library; title, name: string;
                kinds: set[DataKind]): bool =
  ## Is there nothing yet with this name, or can it go?
  not kinds.anyIt(library.hasCollection(it, name)) or
    display.confirm(Message(heading: title, isLine: true,
      text: tr("<{name}> will be lost forever. Proceed ?", name = name)))

proc askForName*(display: Display; library: Library; title, suggested: string;
                 kinds: set[DataKind]): Option[string] =
  ## What a database or photos are to be called in the library; none if the player gives up.
  const mostLetters = 30
  let typed = display.askForText(TextRequest(title: title, mostLetters: mostLetters,
    prompt: tr"Please enter a name for it", text: suggested))
  let name = typed.get("").toFolderName
  if name != "" and display.mayReplace(library, title, name, kinds): some(name) else: none(string)

proc chooseName(task: DataImport; kinds: set[DataKind]; database: Option[NewDatabase]):
    Option[string] =
  ## The same for what is imported. Only what is not from Championship Manager itself needs a name.
  let library = task.shelf.store.library
  let known = task.found.findKnownName(kinds)
  if known.isNone:
    let suggested = if database.isSome: database.get.draft.suggestName(database.get.season)
                    else: tr"Photos"
    task.display.askForName(library, title(), suggested, kinds)
  elif task.display.mayReplace(library, title(), known.get, kinds): known
  else: none(string)

proc copy(task: DataImport; kinds: set[DataKind]; name: string; database: Option[NewDatabase]) =
  ## Raises an `IOError` or an `OSError` if that is not possible.
  let library = task.shelf.store.library
  for kind in kinds:
    task.display.showBusy(Message(heading: title(), isLine: true,
      text: tr("Copying {files}", files = kind.trName)), noticeableTime)
    let source = task.found[kind]
    case kind
    of databaseData:
      library.keep(name, database.get.draft, database.get.files, database.get.season)
    of photoData: library.bringPhotos(name, source)
    of commentData: library.bringComments(source)
    of soundData: library.bringSounds(source)

proc use(task: DataImport; kinds: set[DataKind]; name: string) =
  ## Whoever has looked for photos or sounds wants to see or to hear them.
  let store = task.shelf.store
  if photoData in kinds: store.keepPhotos(name)
  if soundData in kinds:
    task.display.preferences.incl store.findSounds * soundPreferences
    store.keepPreferences(task.display)
  task.shelf.lookAgain

proc bring(task: DataImport; kinds: set[DataKind]): bool =
  ## Copy all this into the program. False if nothing comes of it.
  result = false
  let display = task.display
  var database = none(NewDatabase)
  if databaseData in kinds:
    database = task.readDatabase
    if database.isNone: return
  var name = ""
  if kinds * {databaseData, photoData} != {}:
    let chosen = task.chooseName(kinds * {databaseData, photoData}, database)
    if chosen.isNone: return
    name = chosen.get
  try: task.copy(kinds, name, database)
  except IOError, OSError:
    display.tell(Message(heading: title(), title: tr"Not Copied",
      text: tr"The files could not be copied. Perhaps the disk is full."))
    return
  result = true
  task.use(kinds, name)
  if database.isSome: display.tellMoves(database.get.draft, database.get.moves)
  display.tell(Message(heading: title(), title: tr"Ready",
    text: if database.isSome: tr("New games can use the database <{name}> now.", name = name)
          else: tr"All of it is in ChampyToo now."))

proc importData*(display: Display; shelf: GameShelf) =
  ## Let the player look for files that the program can use, and copy them.
  let task = DataImport(display: display, shelf: shelf)
  discard display.search(FolderSearch(title: title(),
    question: tr"Where Are the Database, Photos or Sounds ?", places: usualPlaces(),
    prompt: tr"Please enter full path name of directory",
    look: proc (folder: string): Finds =
      task.found = folder.findData
      task.found.describe(folder),
    take: proc (folder: string; row: int): bool =
      let kinds = task.found.kindsIn
      if kinds.len == 1: task.bring(kinds.toSet)
      elif row == 0: task.bring(kinds.toSet)
      else: task.bring({kinds[row - 1]})))
