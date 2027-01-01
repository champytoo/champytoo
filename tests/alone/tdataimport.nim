## Bringing databases, photos, comments and sounds into the program.

import std/[options, os, sequtils, strutils]
import helpers/[folders, invented_worlds, own_games, suites]
import app/[photos, window_display]
import io/[databases, game_files, official_databases]
import sim/[clubs, games]
import sim/start/[entries, team_intake]
import ui/[display, game_options, list_pages, menus, messages, page, page_parts, pictures]
import world/[database_drafts, game_store]

# --- Made up mistakes ---

const
  folderName = when defined(windows): "My [old] games" else: "My [old] games?"
  importData = startTargets[importDataItem]
  noName = '\b'.repeat(10) ## to delete what is suggested
  (typed, everything) = (cornerTarget, actionTarget) ## on the page of a folder

type Move = tuple[count: int; country, before, after: string]

proc moveTeams(draft: DatabaseDraft; moves: openArray[Move]) =
  ## Put some clubs into other divisions.
  template teams: untyped = draft.files[teamRecords]
  for (count, country, before, after) in moves:
    var left = count
    for row in 0 ..< teams.len:
      let place = (teams.text(row, "Nation"), teams.text(row, "Division"))
      if left > 0 and place == (country, before):
        teams.write(row, "Division", after)
        dec left
    doAssert left == 0

proc openInvented(): DatabaseDraft = openDraft(openOfficial(inventedFolder))

proc countClubs(draft: DatabaseDraft; division: string): int =
  draft.files[teamRecords].readTeams.countIt(it.division == division)

func withCount(data: string; more: int): string =
  ## The same file, which says that it has more records than there are.
  const countAt = 6 ## before the first record
  let database = data.readDatabase
  var fewer = database
  fewer.delete(0)
  let start = data.len - database.len * (data.len - fewer.contents.len)
  let count = database.len + more
  result = data
  result[start - countAt] = char(count div 128)
  result[start - countAt + 1] = char(count mod 128)

proc writeGame(folder: string; draft: DatabaseDraft) =
  ## The invented game with another database.
  createDir(folder)
  for _, path in walkDir(inventedFolder): copyFile(path, folder / path.extractFilename)
  for kind, file in databaseFiles:
    writeFile(folder / file.toUpperAscii, draft.files[DatabaseKind(kind)].contents)

proc joinIn(draft: DatabaseDraft; year: string) =
  ## Let everybody have joined their club in a year, or do not say when.
  let date = if year == "": "" else: "7." & year
  for row in 0 ..< draft.files[playerRecords].len:
    draft.files[playerRecords].write(row, "Date Joined", date)

proc playAlone(folder: string; words: openArray[string]; clicks: varargs[int]): Played =
  ## Click and type all this in the program, without a copy of the original.
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, gameFolder = "")

suite "a database that is not quite right":
  test "can say that it has more records than there are":
    for file in databaseFiles:
      let data = openOfficial(inventedFolder)(file)
      let database = data.withCount(more = 12).readDatabase
      check database.len == data.readDatabase.len
      check not database.isOlder
      for row in [0, database.len - 1]:
        for field in database.fields:
          if database.isText(field):
            check database.text(row, field) == data.readDatabase.text(row, field)

  test "is still damaged if a record is cut off":
    let data = openOfficial(inventedFolder)(playerFile)
    expect DatabaseError: discard data[0 .. ^2].readDatabase
    expect DatabaseError: discard data[0 .. ^2].withCount(more = 1).readDatabase

  test "gets divisions of the right size, and says which clubs have moved":
    let draft = openInvented()
    check draft.mend.len == 0
    let moves = [(2, "England", "EPR", "ED1"), (3, "England", "ED3", "ENL"),
                 (1, "Scotland", "SD3", "SPR")]
    draft.moveTeams(moves)
    let moved = draft.mend
    for (division, count) in {"EPR": 20, "ED1": 24, "ED2": 24, "ED3": 24, "SPR": 10, "SD3": 10}:
      check draft.countClubs(division) == count
    check moved.countIt(it.before == "ED1" and it.after == "EPR") == 2
    check moved.countIt(it.before == "ENL" and it.after == "ED3") == 3
    check moved.countIt(it.after == "SD3") == 1 # as one goes down from each division above
    let teams = draft.files[teamRecords].readTeams
    for club in moved: check teams[club.entry].division == club.after

  test "stays as it is in a country whose divisions are almost empty":
    let draft = openInvented()
    draft.moveTeams([(10, "Italy", "ISA", "ISC")])
    check draft.mend.len == 0

  test "tells the season by when players have joined their clubs":
    check openInvented().guessSeason == 1997
    for (year, season) in {"02": 2002, "25": 2025, "96": 1997, "": 1997}:
      let draft = openInvented()
      draft.joinIn(year)
      check draft.guessSeason == season

suite "what is in a folder":
  test "is found in it, or else in those within it, but not further away":
    let folder = newFolder()
    check folder.findData == default(FoundData)
    let (near, far) = (folder / "a" / "b", folder / "a" / "b" / "c" / "d" / "e")
    createDir(far)
    writeFile(far / "ENG_MTCH.TXT", "")
    check folder.findData[commentData] == ""
    copyDir(inventedFolder, near / folderName)
    let found = folder.findData
    check found[databaseData] == near / folderName
    check found[photoData] == near / folderName
    check found[soundData] == ""

  test "is not searched for in all folders of the player":
    let folder = newFolder()
    copyDir(inventedFolder, folder / "games")
    let before = getEnv(homeVariable)
    putEnv(homeVariable, folder)
    defer: putEnv(homeVariable, before)
    check folder.findData == default(FoundData)
    check folder.parentDir.findData == default(FoundData)
    check (folder / "games").findData[databaseData] == folder / "games"

suite "the library":
  test "has names that any system allows":
    for (typed, name) in {"2026/27": "2026-27", " My: game? ": "My- game-", "..": "", "": "",
                          "Größe": "Größe", "a.b.": "a.b"}:
      check typed.toFolderName == name

  test "keeps what was there before if something cannot be copied":
    let library = openLibrary(newFolder())
    library.keepDatabase("Mine", [("one.txt", "before")])
    expect IOError, OSError:
      library.keepDatabase("Mine", [("one.txt", "after"), ("no" & DirSep & "such.txt", "")])
    library.keepDatabase("Other", [("one.txt", "")])
    check library.hasCollection(databaseData, "Mine")

suite "importing game data":
  test "brings a database, photos and comments, and then a new game can begin":
    let (folder, source) = (newFolder(), newFolder() / folderName)
    copyDir(inventedFolder, source)
    let start = folder.playAlone(@[source, "", ""] & @newGameNames,
      @[importData, typed, everything, yesTarget, doneTarget] & @newGameClicks)
    check start.clicker.findPages("There is no database").len == 0
    check start.world.game.players.len > 0
    check start.display.photos.has(Photo(file: "gen_3.pcx"))
    let store = newGameStore(folder)
    check store.library.listAll.mapIt((it.kind, it.found.name)) ==
      [databaseData, photoData, commentData].mapIt((it, "1997-98"))
    # What it came from can go away, and is not changed.
    for path in walkDirRec(inventedFolder, relative = true):
      check readFile(source / path) == readFile(inventedFolder / path)
    let read = store.openUsual
    for file in @databaseFiles & commentaryFile:
      check read(file) == openOfficial(source)(file)

  test "does not offer what is there already":
    let folder = newFolder()
    discard folder.playAlone([inventedFolder, "", noName & "Mine"], importData, typed, everything,
                             yesTarget, doneTarget)
    let again = folder.playAlone([inventedFolder], importData, typed)
    for words in ["Database: Mine Already imported", "Photos: Mine Already imported",
                  "Commentary: Mine Already imported"]:
      check again.clicker.findPages(words).len == 1
    check again.clicker.findPages("Ready to import").len == 0
    check not again.clicker.has(everything)
    let source = newFolder()
    copyDir(inventedFolder, source)
    writeFile(source / "ENG_MTCH.TXT", "another one")
    let other = folder.playAlone([source], importData, typed)
    check other.clicker.has(everything)
    check other.clicker.findPages("Commentary Ready to import").len == 1

  test "asks when the first season is, also if the files are for the usual one":
    let folder = newFolder()
    let start = folder.playAlone(@[inventedFolder, "\b\b\b\b2026", ""] & @newGameNames,
      @[importData, typed, everything, yesTarget, doneTarget] & @newGameClicks)
    check start.clicker.findPages("The files seem to be for 1997").len > 0
    check start.world.game.season == 2026
    let database = newGameStore(folder).library.listDatabases[0]
    check openOfficial(database.folder).readSeason == DatabaseSeason(first: 2026, inFiles: 1997)

  test "asks for it again if no game can begin then":
    let (folder, source, draft) = (newFolder(), newFolder(), openInvented())
    draft.joinIn("02")
    draft.moveTeams([(1, "England", "EPR", "ED1")])
    source.writeGame(draft)
    let start = folder.playAlone(@[source, "\b\b\b\b1066", "\b\b\b\b2026", ""] & @newGameNames,
      @[importData, typed, everything, doneTarget, yesTarget, doneTarget, doneTarget] &
        @newGameClicks)
    check start.clicker.findPages("Database: 02/03 (modified) Ready to import").len > 0
    check start.clicker.findPages("The files seem to be for 2002").len > 0
    check start.clicker.findPages("any year from 1995 to 2090").len == 1
    check start.clicker.findPages("Moved Clubs").len == 1
    check start.world.game.today == some(Date(year: 2026, month: 7, day: 16))
    let library = newGameStore(folder).library
    check library.listDatabases.mapIt(it.name) == @["2026-27"]
    check openOfficial(library.listDatabases[0].folder).readSeason ==
      DatabaseSeason(first: 2026, inFiles: 2002)
    # It is known again, although some clubs were moved.
    let again = folder.playAlone([source], importData, typed, doneTarget)
    check again.clicker.findPages("Database: 26/27 Already imported").len == 1

  test "says so if a database is damaged, and brings the rest":
    let (folder, source) = (newFolder(), newFolder())
    source.writeGame(openInvented())
    writeFile(source / "PLAYERS.DB1", "no database")
    let start = folder.playAlone([source, "Grounds"], importData, typed, everything, doneTarget,
                                 doneTarget)
    check start.clicker.findPages("cannot be read").len == 1
    let library = newGameStore(folder).library
    check library.listDatabases.len == 0
    check library.list(photoData).len == 1

  test "asks before it replaces something":
    let (folder, source, draft) = (newFolder(), newFolder(), openInvented())
    draft.joinIn("96")
    source.writeGame(draft)
    discard folder.playAlone([inventedFolder, "", noName & "Mine"], importData, typed, everything,
                             yesTarget, doneTarget)
    let start = folder.playAlone([source, "", noName & "Mine"], importData, typed, everything,
                                 yesTarget, noTarget)
    check start.clicker.findPages("<Mine> will be lost forever.").len == 1

  test "says which files a folder lacks":
    let source = newFolder()
    copyFile(inventedFolder / "TMDATA.DB1", source / "tmdata.db1")
    let start = newFolder().playAlone([source], importData, typed, doneTarget)
    check start.clicker.findPages("There are no files PLAYERS.DB1 and MGDATA.DB1 here.").len == 1

  test "says which files of a database are missing also if there is something else":
    let source = newFolder() / folderName
    source.writeGame(openInvented())
    removeFile(source / "PLAYERS.DB1")
    for place in [source, source.parentDir]: # also if it is in a folder within that
      let folder = newFolder()
      let start = folder.playAlone([place, "Grounds"], importData, typed, everything, doneTarget)
      check start.clicker.findPages("Database not complete: PLAYERS.DB1 is missing").len == 1
      check start.clicker.findPages("not imported, as the file PLAYERS.DB1 is missing").len == 1
      check newGameStore(folder).library.list(photoData).len == 1

  test "says so if a folder is hidden from the program, and not that it is empty":
    let source = newFolder()
    source.forbid(reading)
    defer: source.allow
    check not source.mayLookInto
    let start = newFolder().playAlone([source], importData, typed, doneTarget)
    check start.clicker.findPages("ChampyToo is not allowed to open this folder.").len == 1
    check start.clicker.findPages("Look for a folder, ZIP, ISO or IMG file").len == 1 # before it
    check start.clicker.findPages("Privacy & Security").len == (if defined(macosx): 1 else: 0)

  test "looks into a ZIP file as if it were a folder":
    let (folder, source) = (newFolder(), newFolder())
    inventedFolder.zipFolder(source / "game.zip", inner = "CM2")
    let start = folder.playAlone([source, "", noName & "Mine"], importData, typed,
                                 firstPickTarget + 1, everything, yesTarget, doneTarget)
    check start.clicker.findPages("game.zip ZIP file").len == 1
    check start.clicker.findPages("Database: 97/98 (modified) Ready to import").len == 1
    let store = newGameStore(folder)
    let library = store.library
    let imported = store.openDatabase(library.listDatabases[0].folder)
    for file in @databaseFiles & commentaryFile:
      check imported(file) == openOfficial(inventedFolder)(file)
    check library.list(photoData)[0].countPhotos == Collection(folder: inventedFolder).countPhotos

  test "looks into a CD in a ZIP file, and does not count it as a folder":
    let source = newFolder()
    createDir(source / "cds")
    inventedFolder.isoFolder(source / "cds" / "cm2.iso", inner = "CM2")
    (source / "cds").zipFolder(source / "game.zip", inner = "Games/97")
    let cd = source / "game.zip" / "Games" / "97" / "cm2.iso"
    check (source / "game.zip").findData[databaseData] == cd / "CM2"
    let start = newFolder().playAlone([cd.parentDir], importData, typed, doneTarget)
    check start.clicker.findPages("cm2.iso ISO file").len == 1

  test "says so if a CD cannot be opened in a ZIP file":
    let source = newFolder()
    createDir(source / "cds")
    writeFile(source / "cds" / "cm2.img", "no CD")
    (source / "cds").zipFolder(source / "game.zip")
    let start = newFolder().playAlone([source / "game.zip"], importData, typed, firstPickTarget + 1,
                                      doneTarget)
    check start.clicker.findPages("cm2.img IMG file").len == 1
    check start.clicker.findPages("This CD cannot be opened inside a ZIP file.").len == 1

  test "says so if a ZIP file cannot be opened":
    let source = newFolder()
    writeFile(source / "game.zip", "no ZIP file")
    let start = newFolder().playAlone([source], importData, typed, firstPickTarget + 1, doneTarget)
    check start.clicker.findPages("This ZIP file cannot be opened.").len == 1

  test "begins where the player has their own folders":
    let start = newFolder().playAlone([], importData, doneTarget)
    check start.clicker.findPages("Parent folder").len == 1
    check start.clicker.findPages("Files are imported to").len == 1

suite "several databases":
  proc newFolderWith(names: varargs[string]): string =
    result = newFolder()
    let library = newGameStore(result).library
    for name in names:
      library.keep(name, openInvented(), openOfficial(inventedFolder),
                   DatabaseSeason(first: name.parseInt, inFiles: 1997))

  test "are offered for each new game":
    let folder = newFolderWith("1997", "2030")
    for (row, year) in {0: 1997, 1: 2030}:
      let clicks = @[newGameClicks[0], firstPickTarget + row] & newGameClicks[1 .. ^1]
      # The second game replaces the first one.
      let start = if row == 0: folder.playAlone(newGameNames, clicks)
                  else: newFolderWith("1997", "2030").playAlone(newGameNames, clicks)
      check start.clicker.findPages("Choose a Database").len == 1
      check start.world.game.season == year

  test "are not asked about if there is only one":
    let start = newFolderWith("2030").playAlone(newGameNames, newGameClicks)
    check start.clicker.findPages("Choose a Database").len == 0

suite "the photos of the versions before":
  proc newOlderFolder(): string =
    ## A folder with such photos, which have other names and are in two places.
    result = newFolder()
    createDir(result / "STADPICS")
    for name in ["STADPIC1", "STADPIC2", "STADPIC3", "STADPIC4", "STADPIC5", "SPURS",
                 "STADPICS/ARSENAL", "STADPICS/WEST_HA2"]:
      copyFile(inventedFolder / "GEN_1.PCX", result / name & ".PCX")

  test "are imported with those of the grounds, under the names that pages look for":
    let (folder, source) = (newFolder(), newOlderFolder())
    let start = folder.playAlone([source, noName & "Older"], importData, typed, everything,
                                 doneTarget)
    check start.clicker.findPages("Photos Ready to import").len > 0
    check start.display.photos.current.startsWith("stadpic") # from now on, not that of the program
    let photos = newGameStore(folder).library.list(photoData)
    check photos.mapIt(it.name) == ["Older"]
    check photos[0].countPhotos == 8
    for club in ["Arsenal", "Tottenham", "West Ham"]:
      check Club(englishShortName: club).groundPhotos.anyIt(
        start.display.photos.has(Photo(file: it)))
    let again = folder.playAlone([source], importData, typed)
    check again.clicker.findPages("Photos: Older Already imported").len == 1

suite "several collections of photos":
  test "can be changed at any time":
    let folder = newFolder()
    folder.bringGame(inventedFolder)
    let library = newGameStore(folder).library
    library.bringPhotos("Others", inventedFolder)
    let options = startTargets[StartItem.choicesItem]
    let names = library.list(photoData).mapIt(it.name)
    check names.len == 2 and names[1] == "Others"
    let start = folder.playUntilClosed(newAutosave(""), [],
      [options, displaySection.targetOf, ord(photosOption), firstPickTarget + 1])
    check start.clicker.findPages("Others").len > 0
    check newGameStore(folder).settings.photos == "Others"
    let photos = folder / "data" / "photos"
    check newGameStore(folder).findPhotos == photos / "Others"
    check library.find(photoData, "gone") == photos / "1997-98"

  test "stay as they are when the player imports others":
    let (folder, source) = (newFolder(), newFolder())
    folder.bringGame(inventedFolder)
    copyFile(inventedFolder / "GEN_1.PCX", source / "STADPIC1.PCX")
    let start = folder.playAlone([source, noName & "1990"], importData, typed, everything,
                                 doneTarget)
    check start.clicker.findPages("This is in ChampyToo now: Photos <1990>.").len > 0
    let store = newGameStore(folder)
    check store.library.list(photoData).mapIt(it.name) == ["1990", "1997-98"]
    check store.findPhotos.lastPathPart == "1997-98"
    check start.display.photos.has(Photo(file: "gen_3.pcx"))

# --- Imported data ---
# The page in the options where the player sees all of it.

suite "the page about the imported data":
  const
    toPage = [startTargets[StartItem.choicesItem], dataSection.targetOf]
    (rename, delete) = (1, 2)

  proc fillLibrary(folder: string): Library =
    result = newGameStore(folder).library
    result.keep("1997-98", openInvented(), openOfficial(inventedFolder), usualSeason)
    result.bringPhotos("Mine", inventedFolder)
    result.bringComments("Words", inventedFolder)

  proc play(folder: string; clicks: openArray[int]; words: openArray[string] = []): Played =
    folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, skipsNews = true,
                           gameFolder = "")

  test "says what there is, how large it is, and what is in it":
    let folder = newFolder()
    discard folder.fillLibrary
    let seen = folder.play(@toPage & @[firstPickTarget, doneTarget, firstPickTarget + 1,
                                       doneTarget, firstPickTarget + 2]).clicker
    let teams = openInvented().files[teamRecords].len
    check seen.findPages("Database: 97/98").len > 0
    check seen.findPages("Photos: Mine").len > 0
    check seen.findPages("It has " & $teams & " teams").len == 1
    check seen.findPages("It has the English, Italian, Spanish, German, French, Scottish, Dutch, " &
      "Portuguese and Belgian leagues.").len == 1
    check seen.findPages("photos to have behind the pages").len == 1
    check seen.findPages("What is written during a match").len == 1

  test "counts only the files of each kind, also if the player puts a whole game there":
    let (folder, all) = (newFolder(), newFolder())
    for _, path in walkDir(inventedFolder):
      copyFile(path, all / path.extractFilename.toLowerAscii)
    writeFile(all / commentaryFile, ownCommentary) # instead of the invented game's
    let targets = ["databases", "photos", "comments"].mapIt(folder / it / "Mine")
    for target in targets: copyDir(all, target)
    let before = openLibrary(folder).listAll.map(countBytes)
    for target in targets: writeFile(target / "program.exe", 'x'.repeat(1_000_000))
    let entries = openLibrary(folder).listAll
    check entries.mapIt(it.kind) == [databaseData, photoData, commentData]
    check entries.map(countBytes) == before
    check before[^1] == ownCommentary.len and before.deduplicate.len == before.len

  test "deletes something only when the player is sure":
    let folder = newFolder()
    let library = folder.fillLibrary
    let kept = folder.play(@toPage & @[firstPickTarget, delete, noTarget]).clicker
    check kept.findPages("Your saved games do not need it").len == 1
    check library.listAll.len == 3
    discard folder.play(@toPage & @[firstPickTarget, delete, yesTarget,
                                    firstPickTarget, delete, yesTarget])
    check library.listAll.mapIt(it.kind) == [commentData]

  test "gives something another name, and the photos behind the pages stay the same":
    let folder = newFolder()
    let library = folder.fillLibrary
    newGameStore(folder).keepSettings(Settings(photos: "Mine"))
    library.bringPhotos("Another", inventedFolder)
    let photos = firstPickTarget + 2
    discard folder.play(@toPage & @[photos, rename], ["\b\b\b\bOurs"])
    check library.list(photoData).mapIt(it.name) == ["Another", "Ours"]
    check newGameStore(folder).settings.photos == "Ours"
    discard folder.play(@toPage & @[photos, rename], ["\b\b\b\bOURS"]) # nothing would be lost
    check library.list(photoData).mapIt(it.name) == ["Another", "OURS"]
    discard folder.play(@toPage & @[photos, rename, noTarget], ["\b\b\b\bAnother"])
    check library.list(photoData).len == 2
    discard folder.play(@toPage & @[photos, rename, yesTarget], ["\b\b\b\bAnother"])
    check library.list(photoData).mapIt(it.name) == ["Another"]

  test "leads to the import, but not from within a game":
    let folder = newFolder()
    discard folder.fillLibrary
    let first = folder.play(@toPage & @[actionTarget, doneTarget]).clicker
    check first.findPages("Type a folder").len > 0
    let later = folder.play(@newGameClicks & @[ord(optionsItem), ord(OptionsItem.choicesItem),
                                               dataSection.targetOf], newGameNames).clicker
    check not later.has(actionTarget)
    check later.findPages("You can add more with <Import Game Data>").len > 0

  test "leaves saved games as they are, also without any database":
    let folder = newFolder()
    discard folder.fillLibrary
    let begun = folder.play(@newGameClicks & @[ord(optionsItem), ord(saveItem), yesTarget],
                            newGameNames).world.game
    discard folder.play(@toPage & @[firstPickTarget, delete, yesTarget])
    check newGameStore(folder).library.listDatabases.len == 0
    let restored = folder.play([startTargets[restoreItem], 1]).world.game
    check restored.today == begun.today
    check restored.players.len == begun.players.len
