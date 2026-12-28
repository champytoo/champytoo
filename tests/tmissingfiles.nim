## Games whose folder has a database but not everything else that came with the original.
##
## Needs nothing of the original.

import std/[os, sequtils, strutils]
import app/[photos, window_display]
import io/[comments_file, game_files, official_files]
import sim/random
import ui/[bars, letters, main_menu, pictures, plain_pitch, squad, start_menu]
import world/soundness
import invented_files, own_games, own_leaders, suites
from folders import newFolder

const
  (englishLeague, slot, someClub, first) = (0, 1, 1, 0) ## places in lists
  clicks = [startTargets[newGameItem], englishLeague, doneTarget, slot, someClub, yesTarget,
            doneTarget]
  names = ["", "Ada", "Lovelace"]
  visits = @[ord(squadsItem), first, nameTarget, doneTarget, ord(tacticsButton), doneTarget,
             doneTarget, doneTarget]
  matches = 2
  balls = 303 .. 317 ## the comments on what somebody does with the ball
  happenings = [
    0..4, 100..103, 200..203, 300..317, 400..424, 430..430, 432..432, 455..458, 500..505,
    550..552, 600..607, 650..651, 700..710, 800..805, 900..911, 1000..1005, 1100..1103,
    1200..1208, 1300..1300, 1400..1400, 1500..1500, 1600..1600, 1700..1700, 1800..1800,
    1900..1900, 2000..2000] ## the numbers of all comments in the original's file that it uses
  logos = ["silogo.pcx", "eidos.pcx"]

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
  newFolder().playLeading(names, clicks, hasPlayed, visits, folderWithout(isMissing))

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

  test "is played without the logos":
    let game = playWithout(proc (file: string): bool = file in logos)
    game.checkPlayed
    check game.display.photos.current.startsWith("GEN_")

  test "is played without fonts, or without one of them":
    playWithout(proc (file: string): bool = file.endsWith(".fnt")).checkPlayed
    playWithout(proc (file: string): bool = file == "my4.fnt").checkPlayed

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
