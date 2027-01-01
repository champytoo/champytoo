## The folder with the player's copy of the game, when files are missing or damaged.

import std/[algorithm, options, os, sequtils, strutils, tables]
import zippy/[crc, ziparchives]
import helpers/[invented_worlds, own_games, suites]
import app/[photos, window_display]
import io/[bytes, comments_file, databases, game_files, hall_of_fame_file, official_databases,
           official_texts, sound_files]
import original_saves/original_folder
import sim/[games, random]
import sim/managers/manager_tables
import ui/[menus, page, page_parts, pictures, squad]
import world/soundness
import sim/start/entries except Table
from std/times import initDuration, `+`
from helpers/folders import isoFolder, newFolder, putUnreadable, withWholeSectors, zipFolder
from world/game_store import SavedGameError

# --- Missing files ---
# Games whose folder has a database but not everything else that came with the original.

const
  first = 0 ## places in lists
  visits = @[ord(squadsItem), first, nameTarget, doneTarget, ord(tacticsButton), doneTarget,
             doneTarget, doneTarget]
  matches = 2
  balls = 303 .. 317 ## the comments on what somebody does with the ball
  happenings = [
    0..4, 100..103, 200..203, 300..317, 400..424, 430..430, 432..432, 455..458, 500..505,
    550..552, 600..607, 650..651, 700..710, 800..805, 900..911, 1000..1005, 1100..1103,
    1200..1208, 1300..1300, 1400..1400, 1500..1500, 1600..1600, 1700..1700, 1800..1800,
    1900..1900, 2000..2000] ## the numbers of all comments in the original's file that it uses

proc hasPlayed(clicker: Clicker; world: World): bool =
  let team = world.findLed
  clicker.isAtMenu and team.isSome and world.ownMatches(team.get) >= matches

proc folderWithout(isMissing: proc (file: string): bool): string =
  ## An invented game without some of its files.
  result = newFolder()
  for kind, path in walkDir(inventedFolder):
    if not isMissing(path.extractFilename.toLowerAscii):
      copyFile(path, result / path.extractFilename)

proc playWithout(isMissing: proc (file: string): bool): Played =
  ## Begin a game, look at the tactics, and watch the first matches of a team.
  newFolder().playLeading(newGameNames, newGameClicks, hasPlayed, visits, folderWithout(isMissing))

template checkPlayed(game: Played) =
  check game.wasClosed
  check game.world.findFault == ""
  check game.clicker.findPages("Full Time").len > 0

func isPhoto(file: string): bool = file.endsWith(".pcx")

func isDatabase(file: string): bool = file.endsWith(".db1")

suite "a game with only some of the files":
  test "is played without photos and the picture of the pitch, on those of the program":
    let game = playWithout(proc (file: string): bool = file.isPhoto or file == "pitch.gfx")
    game.checkPlayed
    check game.display.photos.current == ""
    check game.display.photos.loadPitch == drawPitch()

  test "is played without comments on the matches, in the program's own words":
    let game = playWithout(proc (file: string): bool = file == "eng_mtch.txt")
    game.checkPlayed
    check game.clicker.findPages("It is all over").len > 0

  test "is played without careers, more names and best managers":
    let game = playWithout(proc (file: string): bool =
      file in ["plhist98.bin", "exnmes.txt", "hiscores.bin"])
    game.checkPlayed

  test "is played with nothing but its database":
    playWithout(proc (file: string): bool = not file.isDatabase).checkPlayed

suite "the photo of the program":
  test "is as large as those of the original and has no more colors":
    let shown = newPhotos(openGameFiles(newFolder()), Random()).load
    check shown.picture.area == wholePage
    check shown.picture.pixels.len == pictureWidth * pictureHeight
    var places: set[char]
    for place in shown.picture.pixels: places.incl place
    check places <= {'\0' .. '\x3F'} - {'\x10'}

suite "the comments of the program":
  test "say something about all that can happen, and about a free kick in one piece":
    let lines = openOfficial(newFolder())(commentaryFile).readComments
    for numbers in happenings:
      for number in numbers:
        let choice = lines.filterIt(it.number == number)
        check choice.len > 0
        check number notin balls or choice.anyIt('|' notin it.text)

# --- Damaged files ---
# Files of the player's copy of the game that are damaged, or that nobody may read. The game goes
# on without them.

const
  photoFile = "gen_1.pcx"
  pitchFile = "pitch.gfx"
  headerSize = 128

func toPcx(width, height: int; pixels: string; colors = 256): string =
  ## A picture of the kind that the photos are.
  const (rightAt, bottomAt, planesAt, lineSizeAt) = (8, 10, 65, 66)
  result = repeat('\0', headerSize)
  for (at, value) in [(rightAt, width - 1), (bottomAt, height - 1), (lineSizeAt, width)]:
    result.write at, uint16(value and 0xFFFF)
  result[planesAt] = '\1'
  result.add pixels & repeat('\x20', 3 * colors)

proc newPhotosWith(file, contents: string): Photos =
  ## The photos of a folder with nothing but this file, or with one that cannot be read if it has no
  ## contents.
  let folder = newFolder()
  if contents == "": putUnreadable(folder / file)
  else: writeFile(folder / file, contents)
  result = newPhotos(openGameFiles(folder), Random())
  result.choose(Photo(file: photoFile))

suite "photos of any version":
  proc newFolderWith(photos: openArray[string]): string =
    result = newFolder()
    for photo in photos: writeFile(result / photo & ".pcx", toPcx(1, 1, "\1"))

  test "are behind the pages at once, and behind any that wants none of its own":
    let photos = newPhotos(openGameFiles(newFolder()), Random())
    for (series, count) in {"stadpic": 5, "gen_": 48}:
      let names = toSeq(1 .. count).mapIt(series & $it) & "arsenal"
      photos.useFiles(openGameFiles(newFolderWith(names)))
      check photos.current.startsWith(series)
      photos.choose(Photo(file: "arsenal.pcx"))
      photos.choose(Photo(file: "bobby.pcx")) # which is not there
      check photos.current == "arsenal.pcx"
      photos.choose(anyPhoto)
      check photos.current.startsWith(series)

suite "damaged photos":
  let own = newPhotos(openGameFiles(newFolder()), Random()).load

  test "give way to that of the program":
    let whole = newPhotosWith(photoFile, toPcx(4, 2, "\1\2\3\4\xC4\5"))
    check whole.load.picture.pixels == "\1\2\3\4\5\5\5\5"
    for contents in ["", "short", toPcx(4, 2, "\1\2\3\4\xC4\5", colors = 255),
                     toPcx(640, 480, "\1\2"), toPcx(0, 2, "\1\2"), toPcx(4, -3, "\1\2")]:
      check newPhotosWith(photoFile, contents).load == own

  test "are not what the pitch needs, which the program draws too":
    check newPhotosWith(pitchFile, "\2\0\2\0\1\0abcd").loadPitch.pixels == "abcd"
    for contents in ["", "\2", "\2\0\2\0\1\0abc"]:
      check newPhotosWith(pitchFile, contents).loadPitch == drawPitch()

suite "damaged files of a game":
  test "have the comments that are still whole":
    let lines = "\"0100AFree kick\"\n\"(0101AFree kick\"\n\"010\"\n\"9 to 5 is the score\"\n"
    let comments = lines.readComments
    check comments.len == 1
    check comments[0].number == 100

  test "have the careers before the damage":
    const whole = "\1\0" & "\x0BPlayer,Some" & "\7England" & "\x078.12.70" & "\x5E\7Arsenal\x1E\5" &
      "\xFF"
    check whole.readCareers(hasCaps = false).len == 1
    check ("\2" & whole[1 .. ^1]).readCareers(hasCaps = false).len == 1
    for length in [0, 1, 2, 10, whole.high]:
      check whole[0 ..< length].readCareers(hasCaps = false).len == 0

  test "have best managers whose names have no end":
    let best = @[BestManager(name: repeat('n', 100), club: repeat("Ö", 60), points: 7),
                 BestManager(name: "Örn", club: "Þór", points: 5)]
    let again = best.toFile.readBestManagers
    check again[1] == best[1]
    check again[0].points == 7
    check again[0].name == repeat('n', 79)
    check again[0].club == repeat("Ö", 39)
    let filled = repeat('n', 0xA4)
    check filled.readBestManagers[0].name == repeat('n', 80)

  test "are told by their own names when a game of the original is read":
    let folder = newFolder()
    writeFile(folder / "gndata1.s16", repeat('\0', 471))
    proc readNothing(name: string): string = raise newException(IOError, "nobody may read this")
    let games = folder.listOriginalGames
    check games.len == 1
    try:
      discard folder.readOriginalGame(games[0], readNothing, Random())
      check false
    except SavedGameError as error: check "ENG_MTCH.TXT cannot be read" in error.msg

suite "damaged databases":
  test "are told from good ones by the width of their numbers":
    for (width, isGood) in [(0, false), (1, true), (8, true), (9, false), (200, false)]:
      let data = "\1\0" & "\3Age\0" & char(width) & "\0\0" & "\0\1" & repeat('\0', 4) &
        repeat('\1', width)
      if isGood: check data.readDatabase.number(0, "Age").isSome
      else:
        expect DatabaseError: discard data.readDatabase

  test "have no dates with numbers that are too large":
    for text in ["1.1." & repeat('9', 30), repeat('9', 30) & ".1.70"]: check text.toDate.isNone
    for year in ["9223372036854775807", repeat('9', 30), "-1"]: check toMonth("7." & year).isNone
    check toMonth("7.05") == some(Month(month: 7, year: 2005))

suite "damaged recordings":
  proc writeSounds(list: string): string =
    result = newFolder()
    for folder in ["COMMENT", "TEAMS", "SOUNDS"]: createDir(result / folder)
    writeFile(result / "SND.LIS", list)

  test "leave the others as they are":
    let folder = writeSounds("0100 1 0 ODD.RAW\n" & repeat('9', 30) & " 1 0 ODD.RAW\n" &
                             "0102 1 1 GONE.RAW\n")
    writeFile(folder / "COMMENT" / "ODD.RAW", "12345")
    for path in ["COMMENT" / "GONE.RAW", "SOUNDS" / "CROWD.PCM"]:
      putUnreadable(folder / path)
    writeFile(folder / "TEAMS" / "ARSENAL.RAW", "abc")
    let recordings = openRecordings(folder)
    check recordings.noise(crowdNoise) == ""
    check recordings.read(recordings.speechesOn([100], hasName = false)[0], "") == "1234"
    check recordings.read(recordings.speechesOn([102], hasName = true)[0], "arsenal.raw") == "ab"

  test "are none if the list of them cannot be read":
    let folder = writeSounds("")
    removeFile(folder / "SND.LIS")
    putUnreadable(folder / "SND.LIS")
    check not openRecordings(folder).hasSpeeches

# --- Archives ---

proc zip(files: openArray[(string, string)]): string =
  ## A ZIP file with these, by their names and contents.
  result = newFolder() / "Game.ZIP"
  writeFile(result, createZipArchive(files.toTable))

func toStoredZip(files: openArray[(string, string)]): string =
  ## The same as the contents of a ZIP file, in which nothing is packed.
  result = ""
  var list = ""
  for (name, contents) in files:
    var facts = '\0'.repeat(26)
    for (at, number) in {10: contents.crc32, 14: uint32(contents.len), 18: uint32(contents.len),
                         22: uint32(name.len)}: facts.write(at, number)
    var place = '\0'.repeat(14)
    place.write(10, uint32(result.len))
    list.add "PK\1\2\0\0" & facts & place & name
    result.add "PK\3\4" & facts & name & contents
  var ending = "PK\5\6" & '\0'.repeat(18)
  for at in [8, 10]: ending.write(at, uint16(files.len))
  ending.write(12, uint32(list.len))
  ending.write(16, uint32(result.len))
  result.add list & ending

proc watchUnpacking(folder: string): ref seq[float] =
  ## What is told from now on, while CDs are unpacked to a folder.
  let parts = new seq[float]
  unpackCdsIn(folder, proc (part: float) = parts[].add part)
  parts

proc damage(path, name: string) =
  ## Change the first bytes of a file in a ZIP file, which come behind its name and a few facts.
  const factsSize = 20
  var contents = readFile(path)
  let start = contents.find(name) + name.len + factsSize
  for at in start ..< start + 4: contents[at] = '\xFF'
  writeFile(path, contents)

suite "archives":
  const
    listMark = "PK\1\2" ## in front of each file in the list of a ZIP file
    text = "a comment, and a comment, and a comment"

  test "have the same files as the folder from which they were made":
    let folder = newFolder()
    inventedFolder.zipFolder(folder / "a.zip", inner = "CM2")
    inventedFolder.isoFolder(folder / "b.iso", inner = "CM2")
    inventedFolder.isoFolder(folder / "c.ISO", inner = "CM2", hasLongNames = true)
    check folder.listArchives == @[folder / "a.zip", folder / "b.iso", folder / "c.ISO"]
    for archive in folder.listArchives:
      check archive.mayLookInto and archive.listFolders == @[archive / "CM2"]
      let inner = archive / "CM2"
      check inner.hasFolder and not (archive / "CM3").hasFolder
      check toSeq(inner.walkFolder).len == toSeq(walkDir(inventedFolder)).len
      for kind, path in walkDir(inventedFolder):
        if kind != pcFile: continue
        check readAny(inner / path.extractFilename) == readFile(path)
        check sizeOfAny(inner / path.extractFilename) == path.getFileSize
      check inner.openGameFiles.missingFiles.len == 0

  test "can be CDs with all bytes of their sectors, also in a ZIP file":
    let folder = newFolder()
    inventedFolder.isoFolder(folder / "a.iso", inner = "CM2")
    let iso = readFile(folder / "a.iso")
    for (name, mode) in {"b.img": '\1', "c.img": '\2'}:
      writeFile(folder / name, iso.withWholeSectors(mode))
    let zip = zip({"Game/a.iso": iso, "Game/b.IMG": iso.withWholeSectors, "Game/c.cue": text})
    check zip.listFolders == @[zip / "Game"]
    check (zip / "Game").listFolders.mapIt(it.findKind.get) == @[isoArchive, imgArchive]
    check (zip / "Game").listArchives.len == 0 and readAny(zip / "Game" / "c.cue") == text
    for cd in folder.listArchives & (zip / "Game").listFolders:
      check cd.mayLookInto and cd.listFolders == @[cd / "CM2"]
      for kind, path in walkDir(inventedFolder):
        if kind == pcFile: check readAny(cd / "CM2" / path.extractFilename) == readFile(path)

  test "can be CDs that are larger than what the program unpacks at a time":
    let (folder, source, work) = (newFolder(), newFolder(), newFolder())
    var (noise, random) = ("", Random(state: 1))
    while noise.len < 3_000_000: # with parts that come again from as far away as possible
      for _ in 1 .. 8_192: noise.add char(random.below(256))
      for back in [32_768, 8_192, 1]:
        for _ in 1 .. 9_000: noise.add noise[max(0, noise.len - back)]
    writeFile(source / "NOISE.RAW", noise)
    source.isoFolder(folder / "a.iso", inner = "CM2")
    let iso = readFile(folder / "a.iso")
    writeFile(folder / "stored.zip", {"a.iso": iso}.toStoredZip)
    let parts = work.watchUnpacking
    defer: unpackCdsIn("", nil)
    for archive in [zip({"a.iso": iso}), folder / "stored.zip"]:
      check readAny(archive / "a.iso" / "CM2" / "NOISE.RAW") == noise
    check parts[].len > 2 and parts[] == parts[].sorted and parts[][^1] == 1
    forgetArchive()
    check toSeq(walkDir(work)).len == 0

  test "leave a CD closed if its data is damaged, or if there is more of it than the list says":
    let folder = newFolder()
    inventedFolder.isoFolder(folder / "a.iso", inner = "CM2")
    let path = zip({"a.iso": readFile(folder / "a.iso")})
    let whole = readFile(path)
    const sizeAt = 24 ## in a line of the list
    for (at, change) in {whole.len div 2: "\xFF\xFF\xFF\xFF", whole.find(listMark) + sizeAt: "\1"}:
      check (path / "a.iso").hasFolder
      writeFile(path, whole[0 ..< at] & change & whole[at + change.len .. ^1])
      forgetArchive()
      check path.mayLookInto and not (path / "a.iso").hasFolder
      writeFile(path, whole)
      forgetArchive()

  test "leave a CD closed that cannot be read in a ZIP file":
    let zip = zip({"a.iso": "no CD", "b.img": '\0'.repeat(100_000), "c.txt": text})
    check zip.mayLookInto and zip.listFolders.len == 0 and readAny(zip / "c.txt") == text
    check zip.listArchives == @[zip / "a.iso", zip / "b.img"]
    for cd in zip.listArchives: check not cd.hasFolder and not cd.mayLookInto

  test "are read again when they have changed":
    let path = zip({"a.txt": text})
    check readAny(path / "a.txt") == text
    writeFile(path, createZipArchive({"a.txt": "", "b.txt": text}.toTable))
    path.setLastModificationTime(path.getLastModificationTime + initDuration(seconds = 2))
    check readAny(path / "a.txt") == "" and readAny(path / "b.txt") == text

  test "show neither what a Mac adds nor what would lead out of them":
    let path = zip({"../a.txt": text, "__MACOSX/._b.txt": text, "C\\d.txt": text, "./e.txt": text})
    check toSeq(path.walkFolder).sorted == @[(path / "C", true), (path / "e.txt", false)]
    check readAny(path / "C" / "d.txt") == text

  test "are told from folders with such a name":
    let folder = newFolder()
    createDir(folder / "a.zip" / "b")
    writeFile(folder / "a.zip" / "c.txt", text)
    copyFile(zip({"a.txt": text}), folder / "d.zip")
    check folder.listFolders == @[folder / "a.zip"] and folder.listArchives == @[folder / "d.zip"]
    check readAny(folder / "a.zip" / "c.txt") == text

  test "cannot be opened if they are damaged, or need a password":
    let whole = readFile(zip({"a.txt": text}))
    let flagsAt = whole.find(listMark) + 8
    var locked = whole
    locked[flagsAt] = char(ord(locked[flagsAt]) or 1)
    for contents in ["", "no ZIP file", whole[0 .. ^30], whole[whole.len div 2 .. ^1], locked]:
      let path = newFolder() / "a.zip"
      writeFile(path, contents)
      check path.findKind == some(zipArchive) and not path.mayLookInto
      check toSeq(path.walkFolder).len == 0
      expect IOError: discard readAny(path / "a.txt")

  test "cannot be opened if they are no ISO files, or are cut off":
    let folder = newFolder()
    inventedFolder.isoFolder(folder / "whole.iso", inner = "CM2")
    let whole = readFile(folder / "whole.iso")
    for size in [0, 2048, 16 * 2048, 17 * 2048, 19 * 2048, 20 * 2048]:
      writeFile(folder / "part.iso", whole[0 ..< size])
      check not mayLookInto(folder / "part.iso")
    writeFile(folder / "part.iso", whole[0 .. ^4000])
    check mayLookInto(folder / "part.iso") # and the files before that are still whole

  test "say so if one of their files is damaged":
    let path = zip({"tmdata.db1": text, "eng_mtch.txt": text})
    for name in ["tmdata.db1", "eng_mtch.txt"]: path.damage(name)
    let read = path.openOfficial
    expect DatabaseError: discard read(teamFile)
    expect IOError: discard read(commentaryFile)
