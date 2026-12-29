## What can be heard of a match, from recordings that are made up here.
##
## Needs nothing of the original.

import std/[options, os, sequtils, strutils, times]
import app/[exchange, loudspeaker, photos, player_input, window_display]
import io/[comments_file, game_files, sound_files]
import play/matches/[match_show, match_sounds]
import play/menus/folder_search
import sim/random
import sim/matches/contests
import ui/[comments, display, lettering, menus, page, page_parts, sounds]
import world/game_store
import invented_files, made_up_contests, scripts, suites
from folders import newFolder

const
  (kickOff, corner, goal, lostBall) = (0, 102, 600, 410)
  longPauses = 2400 ## milliseconds
  bytesPerSecond = 2 * speechRate
  list = """
0000  1 0 START.RAW
0102  2 2 CORNER.RAW 1 HAVE.RAW
0410  1 0 BEHIND.RAW
0600  2 0 SILENT.RAW 0 GOAL.RAW
0601  1 0 LOST.RAW
"""

proc writeSounds(): string =
  ## A folder like that of the older version. Each recording has a letter of its own.
  result = newFolder()
  for folder in ["COMMENT", "TEAMS", "SOUNDS"]: createDir(result / folder)
  writeFile(result / "SND.LIS", list)
  for (name, letter, seconds) in [("START", 'S', 1), ("CORNER", 'c', 2), ("HAVE", 'h', 2),
                                  ("BEHIND", 'b', 1), ("GOAL", 'G', 4)]:
    writeFile(result / "COMMENT" / name & ".RAW", repeat(letter, seconds * bytesPerSecond))
  for file in ["ARSENAL1", "ARSENAL2", "arsenal"]:
    writeFile(result / "TEAMS" / file & ".RAW", repeat('A', bytesPerSecond))
  for noise in Noise: writeFile(result / "SOUNDS" / ($noise).toUpperAscii, repeat($noise, 100))

let olderGame = writeSounds()

type Listener = object
  exchange: Exchange
  script: Script
  show: MatchShow

proc newListener(preferences: set[Preference]; speed = normalSpeed; home = "Arsenal"): Listener =
  ## Somebody at a match that is about to begin.
  let (exchange, script) = (newExchange(), newScript())
  let photos = newPhotos(openGameFiles(inventedFolder), Random(state: 1997))
  let display = newWindowDisplay(exchange, script, photos, readGameFonts().measure)
  (display.preferences, display.matchSpeed) = (preferences, speed)
  let store = newGameStore(newFolder())
  store.keepSoundFolder(olderGame)
  let lines = [kickOff, corner, goal, lostBall].mapIt(
    CommentLine(number: it, text: "Something", pause: longPause))
  result = Listener(exchange: exchange, script: script, show: MatchShow(
    display: display, lines: lines, sounds: newMatchSounds(display, store)))
  var contest = newContest({})
  contest.clubOf(homeSide).shortName = home
  contest.clubOf(homeSide).longName = home
  result.show.sounds.beginMatch(contest)
  result.show.beginPlay(Match())

proc say(listener: Listener; number: int): int =
  ## Show a comment, and return for how many milliseconds.
  let began = listener.script.time
  var random = Random(state: 1)
  listener.show.beginReport(Event(kind: kickOffEvent))
  listener.show.say(Match(), some(Comment(number: number, side: some(homeSide))), random)
  int((listener.script.time - began).inMilliseconds)

proc heard(listener: Listener; kind: SoundKind): seq[string] =
  ## Each recording with the letters that it is made of.
  listener.exchange.takeSounds.filterIt(it.kind == kind)
    .mapIt(it.recording.toSeq.deduplicate(isSorted = true).join)

suite "spoken comments":
  test "have the name of the team before or after them, where one belongs":
    let listener = newListener({spokenComments})
    var spoken: seq[string]
    for _ in 1 .. 30:
      discard listener.say(corner)
      discard listener.say(kickOff)
      spoken.add listener.heard(speechBegins)
    check spoken.deduplicate.len == 3
    for speech in ["cA", "Ah", "S"]: check speech in spoken

  test "leave out what needs a name if there is no recording of it":
    let listener = newListener({spokenComments}, home = "Nobody Rovers")
    discard listener.say(corner)
    check listener.heard(speechBegins).len == 0
    discard listener.say(kickOff)
    check listener.heard(speechBegins) == ["S"]

  test "stay on the page until they are over, and never shorter than without a voice":
    let listener = newListener({spokenComments})
    check listener.say(goal) in 4000 .. 4010
    check listener.say(kickOff) in longPauses .. longPauses + 10

  test "are not said twice in a row, nor when the number had another meaning":
    let listener = newListener({spokenComments})
    for _ in 1 .. 2: discard listener.say(kickOff)
    discard listener.say(lostBall)
    check listener.heard(speechBegins) == ["S"]

  test "are for the normal speed only, and end when the match goes faster":
    let fast = newListener({spokenComments, crowdSounds}, threefoldSpeed)
    check fast.say(goal) in longPauses div 3 .. longPauses div 3 + 10
    check fast.exchange.takeSounds.mapIt(it.kind) == [crowdBegins]
    let listener = newListener({spokenComments})
    listener.script.press(' '.code, initDuration(seconds = 1))
    check listener.say(goal) < 2000
    check listener.exchange.takeSounds.mapIt(it.kind) == [speechBegins, speechEnds]

  test "are only there if the player wants them":
    let listener = newListener({})
    check listener.say(goal) in longPauses .. longPauses + 10
    listener.show.sounds.endMatch
    check listener.exchange.takeSounds.len == 0

suite "the crowd and the referee":
  test "go with the comments, and with the match until it ends":
    let listener = newListener({crowdSounds})
    discard listener.say(goal)
    discard listener.say(kickOff)
    listener.show.sounds.endMatch
    let sounds = listener.exchange.takeSounds
    check sounds.mapIt(it.kind) == [crowdBegins, noiseBegins, noiseBegins, noiseBegins, allEnds]
    let recordings = openRecordings(olderGame)
    check sounds[0 .. 3].mapIt(it.recording) ==
      [crowdNoise, cheerNoise, cheerNoise, shortWhistle].mapIt(recordings.noise(it))

  test "can be played without a device that anybody hears":
    putEnv("SDL_AUDIO_DRIVER", "dummy")
    var speaker = Loudspeaker()
    for kind in SoundKind: speaker.play(@[Sound(kind: kind, recording: "some noise")])
    speaker.close

type Chooser = ref object of Display
  clicks: seq[int]

method show(display: Chooser; page: Page) = discard
method ask(display: Chooser; ignored = none(int)): int =
  result = display.clicks[0]
  display.clicks.delete(0)

proc newChooser(clicks: varargs[int]): Chooser =
  ## Somebody who clicks all this.
  Chooser(lettering: readGameFonts().measure, clicks: @clicks)

suite "the folder with the recordings":
  const homePlace = 0

  test "is looked for when the player first wants to hear something, and remembered":
    let folder = newFolder()
    let store = newGameStore(folder)
    putEnv("HOME", olderGame)
    check newChooser(homePlace, firstFolderTarget).findSounds(store, spokenComments)
    check newGameStore(folder).soundFolder == olderGame
    check newChooser().findSounds(store, crowdSounds)

  test "stays unknown if the player gives up":
    let store = newGameStore(newFolder())
    putEnv("HOME", newFolder())
    check not newChooser(homePlace, doneTarget, doneTarget).findSounds(store, crowdSounds)
    check store.soundFolder == ""
