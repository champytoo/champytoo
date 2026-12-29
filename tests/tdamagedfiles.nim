## Files of the player's copy of the game that are damaged, or that nobody may read. The game goes
## on without them.
##
## Needs nothing of the original.

import std/[options, os, strutils]
import app/photos
import io/[bytes, comments_file, databases, game_files, hall_of_fame_file, official_databases]
import io/[official_texts, sound_files]
import original_saves/original_folder
import sim/[games, random]
import sim/managers/manager_tables
import sim/start/entries except Table
import ui/[page, pictures]
import suites
from folders import newFolder
from world/game_store import SavedGameError

const
  photoFile = "gen_1.pcx"
  pitchFile = "pitch.gfx"
  headerSize = 128

func toPcx(width, height: int; pixels: string; colors = 256): string =
  ## A picture of the kind that the photos are.
  result = repeat('\0', headerSize)
  for (at, value) in [(8, width - 1), (10, height - 1), (66, width)]:
    result.write at, uint16(value and 0xFFFF)
  result[65] = '\1'
  result.add pixels & repeat('\x20', 3 * colors)

proc newPhotosWith(file, contents: string): Photos =
  ## The photos of a folder with nothing but this file, or with one that cannot be read if it has no
  ## contents.
  let folder = newFolder()
  if contents == "": createSymlink(folder / "nowhere", folder / file)
  else: writeFile(folder / file, contents)
  result = newPhotos(openGameFiles(folder), Random())
  result.choose(Photo(file: photoFile))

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
  test "are not looked for elsewhere if it cannot be read where that is":
    let folder = newFolder()
    writeFile(folder / "some.txt", "")
    createSymlink(folder / "nowhere", folder / otherFolderFile)
    check openGameFiles(folder).findPath("some.txt").isSome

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
      createSymlink(folder / "nowhere", folder / path)
    writeFile(folder / "TEAMS" / "ARSENAL.RAW", "abc")
    let recordings = openRecordings(folder)
    check recordings.noise(crowdNoise) == ""
    check recordings.read(recordings.speechesOn(100, hasName = false)[0], "") == "1234"
    check recordings.read(recordings.speechesOn(102, hasName = true)[0], "arsenal.raw") == "ab"

  test "are none if the list of them cannot be read":
    let folder = writeSounds("")
    removeFile(folder / "SND.LIS")
    createSymlink(folder / "nowhere", folder / "SND.LIS")
    check not openRecordings(folder).hasSpeeches
