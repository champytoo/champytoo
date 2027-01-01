## What the program makes of the files of the versions of Championship Manager in other languages.
## The tests of their databases are in `tdatabases.nim`.

import std/[options, os, sequtils, strutils]
import helpers/[folders, invented_worlds, own_games, suites]
import app/[photos, window_display]
import invented/database_files
import io/[game_files, official_texts, sound_files]
import play/matches/match_show
import ui/[game_options, list_pages, menus, page_parts, preferences]
import world/[game_library, game_store]

const
  importData = startTargets[importDataItem]
  (typed, everything) = (cornerTarget, actionTarget) ## on the page of a folder
  noName = '\b'.repeat(10) ## to delete what is suggested
  englishComment = "500 \"The ball is in his hands.\""
  frenchComment = "500 \"Le ballon est dans ses mains.\""

proc writeForeignFolder(commentary = frenchComment; hasVoices = true): string =
  ## The comments, recordings and photos of such a version. Its database says which recordings have
  ## the names of the teams.
  result = newFolder()
  for folder in ["COMMENT", "TEAMS", "SOUNDS"]: createDir(result / folder)
  writeFile(result / "FRE_MTCH.TXT", commentary)
  writeFile(result / "SND.LIS", "0102 2 0 CORNER.RAW 1 HAVE.RAW")
  for noise in Noise: writeFile(result / "SOUNDS" / $noise, repeat($noise, 100))
  let teams = [("Paris Saint-Germain", "Paris SG", "fr01"), ("Lille OSC", "Lille", "silent"),
               ("Allemagne", "Allemagne", "app9")]
  writeFile(result / "TMDATA.DB1", teams.mapIt(@[field("Long Name", it[0]),
    field("Short Name", it[1]), field("wav", it[2])])
    .toDatabase(@["Long Name", "Short Name", "wav"], isOlder = true))
  if not hasVoices: return
  for file in ["COMMENT/CORNER", "COMMENT/HAVE", "COMMENT/1315", "TEAMS/FR01", "TEAMS/APP9"]:
    writeFile(result / file & ".RAW", repeat('v', speechRate))

proc writeNumberedPhotos(folder: string; count: int) =
  for number in 1 .. count:
    copyFile(inventedFolder / "GEN_1.PCX", folder / align($number, 2, '0') & ".PCX")

proc start(folder: string; words: openArray[string]; clicks: varargs[int]): Played =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, gameFolder = "")

suite "comments in other languages":
  test "are told by their words":
    for (sentence, language) in {
        "The keeper makes the save with his legs": english,
        "Le gardien est battu, et le ballon est au fond": french,
        "Il portiere devia il tiro di testa": italian,
        "Het is een doelpunt, wat een schot": dutch,
        "Uma defesa do guarda-redes, e uma bola do lado": portuguese}:
      check guessLanguage("500 \"" & sentence & "\"") == language
    check ownCommentary.guessLanguage == english

  test "are found under the name that their file has":
    let source = writeForeignFolder()
    check source.findData[commentData] == source
    check openOfficial(source)(commentaryFile) == frenchComment

  test "stay beside those in other languages, and the player chooses which ones are used":
    let (folder, source) = (newFolder(), newFolder())
    writeFile(source / "ENG_MTCH.TXT", englishComment)
    newGameStore(folder).library.bringComments("Mine", source)
    proc findUsed(): string = newGameStore(folder).openUsual()(commentaryFile)
    discard folder.start([writeForeignFolder(), noName & "Others"], importData, typed, everything,
                         doneTarget)
    check newGameStore(folder).library.list(commentData).mapIt(it.name) == ["Mine", "Others"]
    check findUsed() == englishComment
    let options = @[startTargets[StartItem.choicesItem], matchesSection.targetOf,
                    ord(commentsOption)]
    for (row, commentary) in {1: frenchComment, 0: englishComment}:
      discard folder.start([], options & @[firstPickTarget + row])
      check findUsed() == commentary

  test "are used at once if there are no others":
    let folder = newFolder()
    discard folder.start([writeForeignFolder(), noName & "Others"], importData, typed, everything,
                         doneTarget)
    check newGameStore(folder).settings.comments == "Others"

  test "say nothing in English, but what comes closest in their own language":
    const spoken = ["0600AGoal de <T>", "0405B<T> repousse le ballon",
                    "0407B<T> le ballon est pris"]
    func read(name: string): string = spoken.mapIt("\"" & it & "\"").join("\n")
    let lines = readLines(read)
    for (number, older) in {455: 405, 458: 407, 606: 600, 600: 600}:
      check lines.filterIt(it.number == number).mapIt(it.text) ==
        lines.filterIt(it.number == older).mapIt(it.text)
    check lines.mapIt(it.text).deduplicate.len == spoken.len

suite "recordings in other languages":
  test "say the names of the teams that the database beside them has":
    let target = newFolder()
    copyRecordings(writeForeignFolder(), target)
    let recordings = openRecordings(target)
    check recordings.filesOfTeam(["Paris Saint-Germain", "Paris SG"]) == ["fr01.raw"]
    check recordings.filesOfTeam(["Somewhere", "Germany"]) == ["app9.raw"] # by its English name
    for name in ["Lille OSC", "Arsenal"]: check recordings.filesOfTeam([name]).len == 0
    check recordings.hasSpeeches

  test "have no extra comments, as nobody knows what the files that no list has say":
    let target = newFolder()
    copyRecordings(writeForeignFolder(), target)
    check fileExists(target / "comment" / "1315.ogg")
    check not openRecordings(target).hasExtras

  test "are heard with the comments in the same language":
    let store = newGameStore(newFolder())
    let (french, english) = (writeForeignFolder(), writeForeignFolder(englishComment))
    for (name, source) in {"French": french, "English": english}:
      store.library.bringComments(name, source)
      store.library.bringSounds(name, source)
    store.library.bringSounds("Another", writeForeignFolder(hasVoices = false))
    for name in ["French", "English"]:
      store.settings.comments = name
      check store.findRecordings.lastPathPart == name
    removeDir(store.findRecordings)
    check store.findRecordings.lastPathPart == "French" # rather than only the noises

  test "make those of a version superfluous that only has the noises":
    let library = newGameStore(newFolder()).library
    let (all, noises) = (writeForeignFolder(), writeForeignFolder(hasVoices = false))
    check noises.findData[soundData] == noises
    library.bringSounds("Mine", all)
    for source in [all, noises]: check library.findCopy(soundData, source) == some("Mine")

suite "photos that only have numbers":
  const count = 32 ## in each of these versions

  test "are behind the pages, under the names that they have in the others":
    let (folder, source) = (newFolder(), newFolder())
    source.writeNumberedPhotos(count)
    let start = folder.start([source, noName & "Mine"], importData, typed, everything,
                             doneTarget)
    check start.display.photos.current.startsWith("stadpic")
    let photos = newGameStore(folder).library.list(photoData)
    check photos.len == 1 and photos[0].countPhotos == count
    check openGameFiles(photos[0].folder).findNames("stadpic", ".pcx").len == count

  test "are left alone if they are not exactly those":
    let source = newFolder()
    source.writeNumberedPhotos(count - 1)
    check source.findData[photoData] == ""

suite "the library of version 0.9.3":
  # It had only one commentary and one collection of sounds, which had no names.
  let source = writeForeignFolder()

  proc newLibrary(): string =
    result = newFolder()
    for kind in ["comments", "sounds"]: createDir(result / "data" / kind)
    writeFile(result / "data" / "comments" / "ENG_MTCH.TXT", frenchComment)
    copyRecordings(source, result / "data" / "sounds")
    for (kind, name) in {"databases": "Official 1997-98 v2.81", "photos": "Official 1997-98",
                         "photos": "Mine"}:
      copyDir(inventedFolder, result / "data" / kind / name)
    result.keepSettings(Settings(photos: "Official 1997-98"))

  test "gets a name for everything, and nothing is lost":
    let folder = newLibrary()
    for _ in 1 .. 2: # The second time there is nothing left to do.
      let store = newGameStore(folder)
      check store.library.listAll.mapIt(it.found.name) ==
        ["Official 1997-98 English v2.81", "Mine", "Official 1997-98 English", "Commentary",
         "Sounds"]
      check store.openUsual()(commentaryFile) == frenchComment
      check store.library.findCopy(soundData, source) == some("Sounds")
      check store.findPhotos.lastPathPart == "Official 1997-98 English"
