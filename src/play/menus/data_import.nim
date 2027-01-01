## Let the player bring databases, photos, comments and sounds into the program, and say which of
## the databases a new game is made from.

import std/[algorithm, options, os, sequtils, setutils, strutils]
import ../../io/[game_files, official_databases, texts]
import ../../sim/[games, players]
import ../../sim/competitions/official_competitions
import ../../sim/start/[entries, first_day, team_intake]
import ../../ui/[database_pages, display, languages, list_pages, menus, names, page, page_parts,
                wording]
import ../../world/[database_drafts, game_library, game_store, new_people]
import folder_search, game_shelf, menus

func title(): string = importDataItem.trName

# --- Databases ---

func shownName*(folder: string): string = folder.lastPathPart.shortenSeason
  ## Such as `Official 97/98 English` for a folder of the library, as it cannot be called so.

func shownName*(collection: Collection): string = collection.name.shortenSeason

proc viewOf*(databases: seq[Collection]; title, advice: string): PickView =
  ## A list of databases, with the first season of each.
  result = PickView(title: title, subtitle: tr"Choose a Database", advice: advice)
  for database in databases:
    result.rows.add PickRow(name: database.shownName, isMarked: true,
                            note: openOfficial(database.folder).readSeason.first.describeSeason)

proc pickDatabase*(display: Display; library: Library; title: string): Option[Collection] =
  ## The only database, or the one that the player chooses; none if they give up, or if there is
  ## none.
  let databases = library.listDatabases
  if databases.len == 0: return none(Collection)
  if databases.len == 1: return some(databases[0])
  var view = databases.viewOf(title, tr"The first season of a game depends on the database.")
  view.canCancel = true
  display.pick(view).map(proc (row: int): Collection = databases[row])

func nameSeason(year: int): string = $year & "-" & align($((year + 1) mod 100), 2, '0')
  ## Such as `1997-98`, which can also be the name of a folder.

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
  ## When a game begins. None if the player gives up. The files alone cannot tell: whoever makes a
  ## database for the original, which always begins in 1997, may move all dates to that time.
  let inFiles = draft.guessSeason
  result = none(DatabaseSeason)
  var year = $inFiles
  while true:
    let typed = display.askForText(TextRequest(title: title(), mostLetters: 4, text: year,
      prompt: tr("The files seem to be for {year}. In which year does the first season begin ?",
                 year = inFiles),
      note: tr("Some databases give a different year from the one they were made for. If you " &
               "change it, all birthdays and contracts move with it. Leagues and cups always " &
               "have the rules of 1997/98.")))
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
    view.rows.add PickRow(name: draft.nameOf(teamRecords, club.entry),
                          note: club.after.nameDivision)
  while display.pick(view).isSome: discard

# --- Import ---

type
  DataImport = ref object
    display: Display
    shelf: GameShelf
    found: FoundData ## in the folder whose page is shown
    wanted: set[DataKind] ## what of it is new
    missing: seq[string] ## files of a database that is only there in part
    names: DataNames ## such as `Official 1996-97 English`, or "" if nobody can tell
  NewDatabase = object
    ## One that has been read, before it is copied.
    draft: DatabaseDraft
    files: ReadOfficial
    season: DatabaseSeason
    moves: seq[MovedClub]

func kindsIn(found: FoundData): set[DataKind] = toSeq(DataKind).filterIt(found[it] != "").toSet

func describe(kind: DataKind; name: string): string =
  ## Such as `Photos: Official 96/97 English`.
  if name == "": kind.trName
  else: tr("{kind}: {name}", kind = kind.trName, name = name.shortenSeason)

proc findImported(library: Library; kind: DataKind; source: string): Option[string] =
  ## The name of what an import would only write again; none if it is new. A database is mended
  ## first, as when it is imported. What cannot be read is new too.
  result = none(string)
  try:
    if kind == databaseData:
      let draft = openDraft(openOfficial(source))
      discard draft.mend
      result = library.findDatabase(draft)
    else: result = library.findCopy(kind, source)
  except DatabaseError, IOError: discard # The player hears of it when they import it.

proc nameNew(found: FoundData; kind: DataKind): string =
  ## What is new, such as `Official 1996-97`, or "" if nobody can tell. A database that somebody has
  ## changed still has a season. Photos get the name of the database beside them.
  result = ""
  try:
    var known = kind.findKnownName(found[kind])
    if kind == photoData and known.isSome and found[databaseData] != "":
      known = some(found.findKnownName({databaseData}).get(known.get))
    result = known.map(nameOfficial).get("")
    if result != "" or kind != databaseData: return
    let draft = openDraft(openOfficial(found[kind]))
    result = tr("{season} (modified)", season = draft.guessSeason.nameSeason)
  except DatabaseError, IOError: discard # as above

func listFiles*(files: openArray[string]): string = files.mapIt(it.toUpperAscii).joinNames
  ## Their names, as the player sees them in a folder.

func describe(task: DataImport): Finds =
  ## What the page of a folder says: what can be imported, all at once, and what has been before.
  result = Finds(subtitle: tr"Choose a Folder", canAct: task.wanted != {})
  for kinds in [task.wanted, task.found.kindsIn - task.wanted]:
    for kind in kinds:
      let isNew = kind in task.wanted
      let note = if isNew: tr"Ready to import" else: tr"Already imported"
      result.rows.add PickRow(name: kind.describe(task.names[kind]), note: note, isMarked: isNew,
                              isFixed: true)
  let (count, files) = (task.missing.len, task.missing.listFiles)
  if result.canAct and count > 0:
    result.rows.add PickRow(isFixed: true,
      name: trCount(count, "Database not complete: {files} is missing",
                    "Database not complete: {files} are missing", files = files))
  result.advice =
    if result.canAct:
      tr"<Import> copies the files into ChampyToo. Your original files are preserved."
    elif count > 0:
      trCount(count, "There is no file {files} here.", "There are no files {files} here.",
              files = files)
    elif result.rows.len > 0: tr"Everything here has already been imported."
    else: tr"Look for a folder, ZIP, ISO or IMG file with a database, photos or sounds of CM2."

proc look(task: DataImport; folder: string): Finds =
  ## See what there is in a folder, and what of it is new.
  let library = task.shelf.store.library
  task.found = folder.findData
  task.missing = if task.found[databaseData] == "": folder.findMissing else: @[]
  task.wanted = {}
  for kind in task.found.kindsIn:
    let source = task.found[kind]
    let imported = library.findImported(kind, source)
    if imported.isNone: task.wanted.incl kind
    task.names[kind] = if imported.isSome: imported.get else: task.found.nameNew(kind)
  task.describe

proc readDatabase(task: DataImport): Option[NewDatabase] =
  ## Read a database, mend it, and ask when it begins if it is not from Championship Manager itself.
  ## None if the player gives up. Raises a `DatabaseError` if it is damaged.
  let source = task.found[databaseData]
  var database = NewDatabase(files: openOfficial(source))
  database.draft = openDraft(database.files)
  database.moves = database.draft.mend
  let isOfficial = task.found.findKnownName({databaseData}).isSome
  let season = if isOfficial: some(database.draft.officialSeason)
               else: task.display.askForSeason(database.draft)
  if season.isNone: return none(NewDatabase)
  database.season = season.get
  some(database)

proc mayReplace(display: Display; library: Library; title, name: string;
                kinds: set[DataKind]): bool =
  ## Is there nothing yet with this name, or can it go?
  not kinds.anyIt(library.hasCollection(it, name)) or
    display.confirm(Message(heading: title, isLine: true,
      text: tr("<{name}> will be lost forever. Proceed ?", name = name.shortenSeason)))

proc askForName*(display: Display; library: Library; title, suggested: string;
                 kinds: set[DataKind]; before = ""): Option[string] =
  ## What a database, photos and so on are to be called in the library; none if the player gives up.
  ## If they have had a name `before`, nothing is lost when that is only written in another way.
  const mostLetters = 30
  let typed = display.askForText(TextRequest(title: title, mostLetters: mostLetters,
    prompt: tr"Please enter a name for it", text: suggested, needsText: true))
  let name = typed.get("").toFolderName
  if name == "": none(string)
  elif cmpIgnoreCase(name, before) == 0 or display.mayReplace(library, title, name, kinds):
    some(name)
  else: none(string)

proc chooseNames(task: DataImport; kinds: set[DataKind]; database: Option[NewDatabase]):
    Option[DataNames] =
  ## The same for all that is imported. Only what is not from Championship Manager itself needs a
  ## name. Photos have the one of the database beside them, but comments and sounds their own.
  let (display, library, found) = (task.display, task.shelf.store.library, task.found)
  var (names, unnamed) = (default(DataNames), kinds)
  for kind in kinds * {commentData, soundData}:
    names[kind] = kind.findKnownName(found[kind]).map(nameOfficial).get("")
    if names[kind] != "": unnamed.excl kind
  var known = if found[databaseData] == "": none(string) else: found.findKnownName({databaseData})
  if known.isNone and databaseData notin kinds: known = found.findKnownName(unnamed)
  if known.isSome or unnamed == {}:
    for kind in unnamed: names[kind] = known.get.nameOfficial
    unnamed = {}
  else:
    let suggested = if database.isSome: database.get.season.first.nameSeason
                    else: toSeq(unnamed)[0].trName
    let typed = display.askForName(library, title(), suggested, unnamed)
    if typed.isNone: return none(DataNames)
    for kind in unnamed: names[kind] = typed.get
  for name in toSeq(names).deduplicate:
    # A copy of the official sounds is only new if it has more than the one that is there.
    let official = toSeq(kinds - unnamed - {soundData}).filterIt(names[it] == name).toSet
    if not display.mayReplace(library, title(), name, official): return none(DataNames)
  some(names)

proc copy(task: DataImport; kinds: set[DataKind]; names: DataNames;
          database: Option[NewDatabase]) =
  ## Raises an `IOError` or an `OSError` if that is not possible.
  let library = task.shelf.store.library
  for kind in kinds:
    let tell = task.display.watchProgress(Message(heading: title(), isLine: true,
      text: tr("Copying {files}", files = kind.trName)), noticeableTime)
    let (name, source) = (names[kind], task.found[kind])
    tell(0)
    case kind
    of databaseData:
      library.keep(name, database.get.draft, database.get.files, database.get.season)
    of photoData: library.bringPhotos(name, source, tell)
    of commentData: library.bringComments(name, source)
    of soundData: library.bringSounds(name, source, tell)
    tell(1)

proc use(task: DataImport; kinds: set[DataKind]; names: DataNames; before: DataNames) =
  ## Whoever has looked for sounds wants to hear them. The photos behind the pages and the comments
  ## stay those that were used `before`, if there were any.
  let store = task.shelf.store
  template settings: untyped = task.display.settings
  func choose(kind: DataKind): string = (if before[kind] == "": names[kind] else: before[kind])
  if photoData in kinds: settings.photos = choose(photoData)
  if commentData in kinds: settings.comments = choose(commentData)
  store.keepSettings(settings)
  if soundData in kinds:
    let sounds = store.findSounds
    if sounds.hasCrowd: settings.preferences.incl crowdSounds
    if settings.commentary == noCommentary and originalCommentary in sounds.commentaries:
      settings.commentary = originalCommentary
    store.keepSettings(settings)
  store.lookAgain

func describeRest(task: DataImport; kinds: set[DataKind]; names: DataNames): string =
  ## What has come without a database, and why there was none.
  let files = toSeq(kinds).mapIt(tr("{kind} <{name}>", kind = it.trName,
                                    name = names[it].shortenSeason))
  result = tr("This is in ChampyToo now: {files}.", files = files.joinNames)
  if task.missing.len > 0:
    result.add " >" & trCount(task.missing.len,
      "The database was not imported, as the file {files} is missing.",
      "The database was not imported, as the files {files} are missing.",
      files = task.missing.listFiles)

proc bring(task: DataImport): bool =
  ## Copy all that is new into the program. False if nothing comes of it.
  result = false
  let display = task.display
  var (kinds, database) = (task.wanted, none(NewDatabase))
  if databaseData in kinds:
    try:
      database = task.readDatabase
      if database.isNone: return
    except DatabaseError as error: # The rest may still be of use.
      display.tell(error[].tellUnreadable(title(), task.found[databaseData].readable))
      kinds.excl databaseData
      if kinds == {}: return
  let names = task.chooseNames(kinds, database)
  if names.isNone: return
  let store = task.shelf.store
  var before = default(DataNames)
  (before[photoData], before[commentData]) =
    (store.findPhotos.lastPathPart, store.findComments.lastPathPart)
  try: task.copy(kinds, names.get, database)
  except IOError, OSError:
    display.tell(Message(heading: title(), title: tr"Not Copied",
      text: tr"The files could not be copied. Perhaps the disk is full."))
    return
  result = true
  task.use(kinds, names.get, before)
  if database.isSome: display.tellMoves(database.get.draft, database.get.moves)
  display.tell(Message(heading: title(), title: tr"Ready",
    text: if database.isSome: tr("New games can use the database <{name}> now.",
                                 name = names.get[databaseData].shortenSeason)
          else: task.describeRest(kinds, names.get)))

proc importData*(display: Display; shelf: GameShelf) =
  ## Let the player look for files that the program can use, and copy them.
  let task = DataImport(display: display, shelf: shelf)
  discard display.search(FolderSearch(title: title(), start: getHomeDir(),
    noteHead: tr("Details", context = "the head of a column"),
    target: shelf.store.library.ownFolder, workFolder: shelf.store.library.ownFolder,
    action: tr"Import",
    prompt: tr"Please enter full path name of directory",
    look: proc (folder: string): Finds = task.look(folder),
    take: proc (folder: string; row: int): bool = task.bring))

# --- Imported data ---
# A list of all that is in the program's folder, where the player can delete it or give it another
# name.

const (renameTarget, deleteTarget) = (1, 2)

func dataTitle(): string = tr"Imported Data"

func describeSize(bytes: BiggestInt): string =
  if bytes < 100_000: tr("{size} kB", size = (bytes + 999) div 1000)
  else: tr("{size} MB", size = formatFloat(bytes.float / 1_000_000, ffDecimal, precision = 1))

proc describeContents(entry: LibraryEntry): string =
  ## What the player may want to know before they delete it.
  let folder = entry.found.folder
  case entry.kind
  of databaseData:
    try:
      let official = openOfficial(folder)
      let draft = openDraft(official)
      let size = tr("For games that begin in {season}. It has {teams} teams, {players} players " &
        "and {managers} managers.", season = official.readSeason.first.describeSeason,
        teams = draft.files[teamRecords].len, players = draft.files[playerRecords].len,
        managers = draft.files[managerRecords].len)
      size & " >" & official.findLeagues.describeLeagues
    except DatabaseError: tr"It is damaged, so that no game can begin with it."
  of photoData: trCount(entry.found.countPhotos, "One photo to have behind the pages.",
                        "{number} photos to have behind the pages.",
                        number = entry.found.countPhotos)
  of commentData: tr"What is written during a match."
  of soundData: tr"What can be heard during a match."

proc viewOf(entries: seq[LibraryEntry]; canImport: bool): PickView =
  result = PickView(canAct: canImport, action: if canImport: tr"Import" else: "",
                    advice: if canImport: "" else: adviceToImport())
  for entry in entries:
    result.rows.add PickRow(name: entry.kind.describe(entry.found.name),
                            note: entry.countBytes.describeSize)

proc rename(display: Display; store: GameStore; entry: LibraryEntry): bool =
  ## Give it another name. False if the player gives up.
  let before = entry.found.name
  let name = display.askForName(store.library, dataTitle(), before, {entry.kind}, before)
  if name.isNone: return false
  entry.found.rename(name.get)
  template follow(chosen: var string) =
    if chosen == before: chosen = name.get
  case entry.kind
  of photoData: display.settings.photos.follow
  of commentData: display.settings.comments.follow
  of databaseData, soundData: discard # Nobody chooses them in the options.
  store.keepSettings(display.settings)
  true

proc delete(display: Display; entry: LibraryEntry): bool =
  ## Delete it, if the player is sure.
  var text = tr("<{name}> will be lost forever.", name = entry.found.shownName)
  if entry.kind == databaseData:
    text.add " " & tr"New games can no longer use it. Your saved games do not need it."
  result = display.confirm(Message(heading: dataTitle(), text: text & " >" & tr"Proceed ?",
    title: tr("Delete {kind}", kind = entry.kind.trName)))
  if result: entry.found.delete

proc isOfficial(entry: LibraryEntry): bool =
  ## Is it a database from Championship Manager itself, and called so? Then the name has to stay.
  ## One that the player has changed is not, and a duplicate with a name of its own is not either.
  entry.kind == databaseData and
    entry.found.findKnownName.map(nameOfficial) == some(entry.found.name)

proc showEntry(display: Display; store: GameStore; entry: LibraryEntry) =
  ## Tell what it is, until the player leaves the page or has changed it.
  var bar = @[barButton(some(deleteTarget), @[tr"Delete"], tiny)]
  if not entry.isOfficial:
    bar.insert barButton(some(renameTarget), @[tr"Rename"], tiny)
  var buttons = newPage(display.lettering)
  buttons.addBar(cornerArea(cornerButtonArea.width * bar.len), bar)
  let message = Message(heading: dataTitle(), title: entry.found.shownName,
                        text: entry.describeContents)
  var isDone = false
  while not isDone:
    let number = display.askAbout(message, buttons)
    try:
      isDone = case number
        of renameTarget: display.rename(store, entry)
        of deleteTarget: display.delete(entry)
        else: true
    except OSError:
      display.tell(Message(heading: dataTitle(), title: tr"Not Possible",
        text: tr"The files are used by another program, or they are read-only."))
      isDone = true

proc showImported*(display: Display; store: GameStore; title: string; sections: Sections;
                   importMore: proc () {.gcsafe.}): int =
  ## Show all that was imported, and let the player change it, or import more if that is possible.
  ## It is one of the sections of a page, and what comes of it is the tab that leads to another one,
  ## or `doneTarget`.
  result = doneTarget
  var pages = Pages(shown: 1)
  while true:
    let entries = store.library.listAll
    var view = entries.viewOf(canImport = importMore != nil)
    pages.count = entries.len.countPages
    pages.shown = min(pages.shown, pages.count)
    (view.title, view.sections, view.pages) = (title, sections, pages)
    display.show(pickPage(display.lettering, view))
    let number = display.ask
    if number == doneTarget or sections.has(number): return number
    if pages.turn(display, number): continue
    if number == actionTarget: importMore()
    else: display.showEntry(store, entries[pages.rowsShown(entries.len).a + number -
                                           firstPickTarget])
    store.lookAgain # as some may have another name now, or be gone
