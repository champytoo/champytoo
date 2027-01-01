## A match as somebody sees and hears it: its speed, its comments and its sounds.

import std/[algorithm, deques, math, options, os, sequtils, strutils, times]
import helpers/[invented_worlds, own_games, own_display, suites]
import app/[exchange, loudspeaker, photos, player_input, window_display]
import io/[bytes, comments_file, game_files, sound_files]
import play/matches/[match_show, match_sounds]
import sim/random
import sim/matches/[contests, course]
import ui/[comments, controls, display, draw_commands, game_options, lettering, menus, page,
           page_parts, running_match, sounds]
import world/game_store
from helpers/folders import bringGame, homeVariable, newFolder

# --- Speed ---
# How fast a match goes that somebody watches, and how they change that.

const
  space = ' '.code
  usualMinute = passagesInMinute * 150 ## milliseconds
  tolerance = 25 ## The game looks at the clock every few milliseconds.
  longComment = 2400 ## milliseconds, with the pause after it
  blink = 107 ## milliseconds, of a goal

type Watcher = object
  exchange: exchange.Exchange
  script: Script
  show: MatchShow

proc newWatcher(speed = normalSpeed): Watcher =
  let (exchange, script) = (newExchange(), newScript())
  let photos = newPhotos(openGameFiles(inventedFolder), Random(state: 1997))
  let display = newWindowDisplay(exchange, script, photos, readGameFonts().measure)
  display.settings.matchSpeed = speed
  Watcher(exchange: exchange, script: script, show: MatchShow(
    display: display, lines: @[CommentLine(number: 5, text: "Kick Off", pause: longPause)]))

proc measure(watcher: Watcher; work: proc ()): int =
  ## How many milliseconds something takes.
  let began = watcher.script.time
  work()
  int((watcher.script.time - began).inMilliseconds)

proc playPassages(watcher: Watcher; passages: Slice[int]): int =
  watcher.measure(proc () =
    for passage in passages:
      watcher.show.beginPassage(isSetPiece = false)
      watcher.show.wait(Match(), passage))

proc playMinute(watcher: Watcher): int = watcher.playPassages(0 ..< passagesInMinute)

proc texts(watcher: Watcher): seq[string] =
  watcher.exchange.takeDrawings.filterIt(it.kind == textCommand).mapIt(it.text)

suite "the speed of a match":
  test "changes with each press of the space bar, and the page says so":
    let watcher = newWatcher()
    watcher.show.beginPlay(Match())
    check "Normal speed" notin watcher.texts
    for (speed, name) in [(fastSpeed, "Fast (2x)"), (fasterSpeed, "Faster (4x)"),
                          (fastestSpeed, "Fastest (8x)"), (normalSpeed, "Normal speed")]:
      watcher.script.press(space)
      discard watcher.playMinute
      check watcher.show.display.settings.matchSpeed == speed
      check name in watcher.texts
      check abs(watcher.playMinute - usualMinute div speedUps[speed]) <= tolerance
      check name notin watcher.texts

  test "goes up and down with a finger, but not from one end to the other":
    let watcher = newWatcher(fasterSpeed)
    watcher.show.beginPlay(Match())
    const (fastest, normal) = ((fastestSpeed, "Fastest (8x)"), (normalSpeed, "Normal speed"))
    for (key, expected) in {fasterKey: fastest, fasterKey: fastest,
                            slowerKey: (fasterSpeed, "Faster (4x)"),
                            slowerKey: (fastSpeed, "Fast (2x)"), slowerKey: normal,
                            slowerKey: normal}:
      watcher.script.press(key.code)
      discard watcher.playMinute
      check watcher.show.display.settings.matchSpeed == expected[0]
      check expected[1] in watcher.texts
      discard watcher.playPassages(0 ..< 4 * passagesInMinute)

  test "leaves nothing of its note behind":
    let lettering = readGameFonts().measure
    let (note, after) = (lettering.speedPage(fastSpeed, isOverOther = false),
                         lettering.withoutSpeed)
    let restored = after.strokes[0].part
    check note.strokes[0].part == restored
    for stroke in note.strokes:
      if stroke.kind != lineStroke: continue
      check restored.covers(stroke.x, stroke.y) and restored.covers(stroke.toX, stroke.toY)

  test "is at first what it was in the match before, and the page says nothing of it":
    let watcher = newWatcher(fastestSpeed)
    watcher.show.beginPlay(Match())
    check abs(watcher.playMinute - usualMinute div 8) <= tolerance
    check "Fastest (8x)" notin watcher.texts

  test "changes in the middle of a comment, whose rest goes at the new one":
    let watcher = newWatcher()
    watcher.show.beginPlay(Match())
    watcher.show.beginReport(Event(kind: kickOffEvent))
    watcher.script.press(space, initDuration(milliseconds = 600))
    let time = watcher.measure(proc () =
      var random = Random(state: 1)
      watcher.show.say(Match(), some(Comment(number: 5)), random))
    check abs(time - (600 + (longComment - 600) div 2)) <= tolerance

  test "changes while a goal blinks, which is over sooner then":
    func isAbout(time, blinks, pause: int): bool = abs(time - (blinks * blink + pause)) <= 60
    for (isPressed, blinks, pause) in [(false, 30, 600), (true, 22, 300)]:
      let watcher = newWatcher()
      watcher.show.lines = @[CommentLine(number: 600, text: "Goal", goalParts: {0})]
      watcher.show.beginPlay(Match())
      watcher.show.beginReport(Event(kind: kickOffEvent))
      if isPressed: watcher.script.press(space, initDuration(milliseconds = 500))
      let time = watcher.measure(proc () =
        var random = Random(state: 1)
        watcher.show.say(Match(), some(Comment(number: 600)), random))
      check time.isAbout(blinks, pause)

  test "does not hold the match up when it goes from the fastest back to the usual":
    let watcher = newWatcher(high(MatchSpeed))
    watcher.show.beginPlay(Match())
    const half = passagesInMinute div 2
    discard watcher.playPassages(0 ..< half)
    watcher.script.press(space)
    check watcher.playPassages(half .. half) <= 150 * 2 + tolerance

# --- Comments ---
# How the comments on a match are chosen, by ChampyToo alone.

func countDraws(first, last: Random): int =
  ## How many numbers were drawn between these.
  const most = 10_000
  var random = first
  result = 0
  while random != last and result < most:
    discard random.below(1)
    inc result

proc drawFor(lines: seq[CommentLine]; number: int): int =
  ## How many numbers it takes to choose a line of the match with its own numbers.
  let show = MatchShow(lines: lines, changesMatch: true)
  let first = Random(state: 1)
  var random = first
  show.say(Match(), some(Comment(number: number)), random)
  countDraws(first, random)

suite "the choice of a comment":
  let lines = @[CommentLine(number: 5, text: "Kick Off")]

  test "takes a line that fits":
    check lines.drawFor(5) == 1

  test "is given up after very many lines that do not fit":
    # With one of 682 lines this happened to Colchester against Peterborough: the original went on
    # with the match after 8002 numbers.
    check lines.drawFor(6) == 8002

  test "needs lines":
    check drawFor(@[], 5) == 0

# --- Sounds ---
# What can be heard of a match, from recordings that are made up here.

const
  (kickOff, corner, goal, lostBall) = (0, 102, 600, 410)
  (cornerTaken, comesToNothing) = (302, 317)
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
                                  ("BEHIND", 'b', 1), ("GOAL", 'G', 4), ("1315", 'x', 1),
                                  ("1613", 'y', 1), ("MAGM_1", 'z', 1)]:
    writeFile(result / "COMMENT" / name & ".RAW", repeat(letter, seconds * bytesPerSecond))
  for file in ["ARSENAL1", "ARSENAL2", "arsenal"]:
    writeFile(result / "TEAMS" / file & ".RAW", repeat('A', bytesPerSecond))
  for noise in Noise: writeFile(result / "SOUNDS" / ($noise).toUpperAscii, repeat($noise, 100))

let olderGame = writeSounds()

type Listener = Watcher

proc newListener(commentary = originalCommentary; hearsCrowd = false; speed = normalSpeed;
                 home = "Arsenal"): Listener =
  ## Somebody at a match that is about to begin.
  result = newWatcher(speed)
  result.show.display.settings.commentary = commentary
  if hearsCrowd: result.show.display.settings.preferences.incl crowdSounds
  result.show.lines = [kickOff, corner, goal, lostBall, cornerTaken, comesToNothing].mapIt(
    CommentLine(number: it, text: "Something", pause: longPause))
  let folder = newFolder()
  copyDir(olderGame, folder / "data" / "sounds" / "Mine") # An import would compress them.
  result.show.sounds = newMatchSounds(result.show.display, newGameStore(folder))
  var contest = newContest({})
  contest.clubOf(homeSide).shortName = home
  contest.clubOf(homeSide).longName = home
  result.show.sounds.beginMatch(contest)
  result.show.beginPlay(Match())

proc say(listener: Listener; number: int): int =
  ## Show a comment, and return for how many milliseconds.
  listener.measure(proc () =
    var random = Random(state: 1)
    listener.show.beginReport(Event(kind: kickOffEvent))
    listener.show.say(Match(), some(Comment(number: number, side: some(homeSide))), random))

proc heard(listener: Listener; kind: SoundKind): seq[string] =
  ## Each recording with the letters that it is made of.
  listener.exchange.takeSounds.filterIt(it.kind == kind)
    .mapIt(it.recording.toSeq.deduplicate(isSorted = true).join)

suite "spoken comments":
  test "have the name of the team before or after them, where one belongs":
    let listener = newListener()
    var spoken: seq[string]
    for _ in 1 .. 30:
      discard listener.say(corner)
      discard listener.say(kickOff)
      spoken.add listener.heard(speechBegins)
    check spoken.deduplicate.len == 3
    for speech in ["cA", "Ah", "S"]: check speech in spoken

  test "leave out what needs a name if there is no recording of it":
    let listener = newListener(home = "Nobody Rovers")
    discard listener.say(corner)
    check listener.heard(speechBegins).len == 0
    discard listener.say(kickOff)
    check listener.heard(speechBegins) == ["S"]

  test "stay on the page until they are over, and never shorter than without a voice":
    let listener = newListener()
    check listener.say(goal) in 4000 .. 4010
    check listener.say(kickOff) in longComment .. longComment + 10

  test "are not said twice in a row, nor when the number had another meaning":
    let listener = newListener()
    for _ in 1 .. 2: discard listener.say(kickOff)
    discard listener.say(lostBall)
    check listener.heard(speechBegins) == ["S"]

  test "are for the normal speed only, and end when the match goes faster":
    let fast = newListener(hearsCrowd = true, speed = fastSpeed)
    check fast.say(goal) in longComment div 2 .. longComment div 2 + 10
    check fast.exchange.takeSounds.mapIt(it.kind) == [crowdBegins]
    let listener = newListener()
    listener.script.press(space, initDuration(seconds = 1))
    check listener.say(goal) < 2000
    check listener.exchange.takeSounds.mapIt(it.kind) == [speechBegins, speechEnds]

  test "are only there if the player wants them":
    let listener = newListener(noCommentary)
    check listener.say(goal) in longComment .. longComment + 10
    listener.show.sounds.fallSilent
    check listener.exchange.takeSounds.len == 0

suite "the crowd and the referee":
  test "leave the murmur when the match goes faster, until it ends":
    let listener = newListener(hearsCrowd = true)
    listener.script.press(space, initDuration(milliseconds = 500)) # while somebody speaks
    for number in [kickOff, goal, corner]: discard listener.say(number)
    check listener.show.display.settings.matchSpeed == fastSpeed
    check listener.exchange.takeSounds.mapIt(it.kind) ==
      [crowdBegins, speechBegins, noiseBegins, noiseBegins, speechEnds]
    listener.show.sounds.fallSilent
    check listener.exchange.takeSounds.mapIt(it.kind) == [allEnds]

  test "go with the comments, and with the match until it ends":
    let listener = newListener(noCommentary, hearsCrowd = true)
    discard listener.say(goal)
    discard listener.say(kickOff)
    listener.show.sounds.fallSilent
    let sounds = listener.exchange.takeSounds
    check sounds.mapIt(it.kind) == [crowdBegins, noiseBegins, noiseBegins, noiseBegins, allEnds]
    let recordings = openRecordings(olderGame)
    check sounds[0 .. 3].mapIt(it.recording) ==
      [crowdNoise, cheerNoise, cheerNoise, shortWhistle].mapIt(recordings.noise(it))

  test "say of the goals that only 97/98 tells apart what they say of any other":
    let recordings = openRecordings(olderGame)
    for number in [606, 607]:
      check recordings.speechesOn([number], hasName = true) ==
        recordings.speechesOn([goal], hasName = true)
    check recordings.speechesOn([goal], hasName = true).len > 0
    check recordings.speechesOn([430], hasName = true).len == 0 # Nobody has spoken about a mistake.

  test "can be played without a device that anybody hears":
    putEnv("SDL_AUDIO_DRIVER", "dummy")
    var speaker = Loudspeaker()
    for kind in SoundKind: speaker.play(@[Sound(kind: kind, recording: "some noise")])
    speaker.close

proc start(folder: string; clicks: openArray[int]; words: openArray[string] = []): Played =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks,
                         gameFolder = inventedFolder)

suite "extra comments":
  proc hear(listener: Listener; numbers: varargs[int]): string =
    ## What is said about these, which come one after the other.
    listener.show.beginPassage(isSetPiece = false)
    for number in numbers: discard listener.say(number)
    listener.heard(speechBegins).join

  proc hearOften(listener: Listener; numbers: varargs[int]): string =
    ## All that can be said.
    var heard: seq[string]
    for _ in 1 .. 40:
      discard listener.hear(goal)
      heard.add listener.hear(numbers)
    heard.sorted.deduplicate(isSorted = true).join(" ")

  test "are only said if the player wants them":
    check "x" notin newListener().hearOften(corner)
    check "x" in newListener(extraCommentary).hearOften(corner)

  test "are not heard any more in the next match when the player has deleted them":
    var listener = newListener()
    let store = newGameStore(newFolder())
    store.library.bringSounds("Mine", olderGame)
    listener.show.sounds = newMatchSounds(listener.show.display, store)
    for canHear in [true, false]:
      listener.show.sounds.beginMatch(newContest({}))
      discard listener.say(kickOff)
      check (listener.heard(speechBegins).len > 0) == canHear
      if canHear: removeDir(store.findRecordings)

  test "can need others before them":
    let listener = newListener(extraCommentary)
    check listener.hearOften(cornerTaken, comesToNothing) == "y"
    check listener.hearOften(comesToNothing) == ""

  test "say so when nothing happens for long":
    let listener = newListener(extraCommentary)
    discard listener.say(kickOff)
    for _ in 1 .. 9: listener.show.beginMinute(Match())
    check listener.heard(speechBegins) == ["S"]
    listener.show.beginMinute(Match())
    check listener.heard(speechBegins) == ["z"]

proc hearFirstMatch(): seq[SoundKind] =
  ## Begin a new game, and play until the first match of the player's team is over.
  let folder = newFolder()
  newGameStore(folder).library.bringSounds("Mine", olderGame)
  let listener = newListener(extraCommentary, hearsCrowd = true)
  folder.bringGame(inventedFolder)
  newGameStore(folder).keepSettings(listener.show.display.settings)
  var heard: seq[SoundKind]
  let game = folder.playLeading(newGameNames, newGameClicks, gameFolder = inventedFolder,
    isDone = proc (clicker: Clicker; world: World): bool =
      heard.add clicker.exchange.takeSounds.mapIt(it.kind)
      let team = world.findLed
      clicker.isAtMenu and team.isSome and world.ownMatches(team.get) > 0)
  check game.clicker.findPages("Full Time").len > 0
  heard

proc openAtKickOff(): seq[ShownPage] =
  ## A kick-off page that names somebody, his own page, and the two that come after that.
  let folder = newFolder()
  let (seen, leader) = (new seq[ShownPage], Leader())
  func findNamed(page: ShownPage): seq[Control] =
    if page.controls.anyIt(it.number == doneTarget): page.controls.filterIt(it.isEntry) else: @[]
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (newGameClicks.toDeque, newGameNames.toDeque)
    clicker.watchesFast = true
    clicker.decide = proc (clicker: Clicker) =
      let page = clicker.exchange.readPage
      let isKickOff = "Kick Off" in clicker.texts[^1] and page.findNamed.len > 0
      if seen[].len == 0 and not isKickOff:
        leader.lead(clicker, world)
        return
      seen[].add page
      case seen[].len
      of 1: clicker.click(page.findNamed[0].number)
      of 2 .. 3: clicker.click(doneTarget)
      else: clicker.leave
  discard folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                          gameFolder = inventedFolder)
  seen[]

suite "a match of a whole game":
  test "waits for the kick-off again after the page of a player":
    let pages = openAtKickOff()
    require pages.len == 4
    check pages[0].opening.start == some(doneTarget)
    check pages[1].controls != pages[0].controls
    check pages[2].controls == pages[0].controls
    check pages[3].controls.len == 0 # nothing is selected while the match goes on

  test "is heard while somebody plays, also with the extra comments":
    let heard = hearFirstMatch()
    check noiseBegins in heard and speechBegins in heard
    let murmur = heard.filterIt(it in {crowdBegins, allEnds}).deduplicate(isSorted = true)
    check murmur == [crowdBegins, allEnds, crowdBegins, allEnds] # nothing at half time

suite "the folder with the recordings":
  const
    options = [startTargets[StartItem.choicesItem], matchesSection.targetOf]
    switches = [ord(crowdOption), ord(speechOption)]

  test "is found from the first menu, and then everything can be heard":
    let folder = newFolder()
    putEnv(homeVariable, olderGame)
    let before = folder.start(@options)
    for switch in switches: check not before.clicker.has(switch)
    check before.clicker.findPages("Add it with <Import Game Data>").len == 1
    let after = folder.start(@[startTargets[importDataItem], actionTarget, doneTarget] & @options,
                             words = [""])
    for switch in switches: check after.clicker.has(switch)
    check crowdSounds in after.display.settings.preferences
    check after.display.settings.commentary == originalCommentary
    let copied = folder / "data" / "sounds" / "Sounds"
    for noise in Noise:
      check openRecordings(copied).noise(noise) == openRecordings(olderGame).noise(noise)
    check fileExists(copied / "teams" / "arsenal1.ogg")

  test "is much smaller when it is copied, and sounds almost the same":
    let (source, target) = (newFolder(), newFolder())
    createDir(source / "comment")
    var voice = ""
    for i in 0 ..< speechRate:
      voice.setLen(voice.len + 2)
      voice.write(2 * i, int16(9000 * sin(i / 10) + 3000 * sin(i / 3)))
    writeFile(source / "SND.LIS", "0102 1 0 VOICE.RAW")
    for name in ["VOICE.RAW", "UNUSED.RAW"]: writeFile(source / "comment" / name, voice)
    copyRecordings(source, target)
    check fileExists(target / "comment" / "unused.ogg") # in no list, but perhaps of use later
    check getFileSize(target / "comment" / "voice.ogg") < voice.len div 4
    let recordings = openRecordings(target)
    let heard = recordings.read(recordings.speechesOn([102], hasName = false)[0], team = "")
    check heard.len == voice.len
    var (loudness, noise) = (0.0, 0.0)
    for i in 0 ..< speechRate:
      let (before, after) = (float(voice.read(2 * i, int16)), float(heard.read(2 * i, int16)))
      loudness += before * before
      noise += (after - before) * (after - before)
    check noise < loudness / 100

  test "can also be used for comments that were never heard before":
    let folder = newFolder()
    newGameStore(folder).library.bringSounds("Mine", olderGame)
    let original = folder.start(@options & switches[1])
    check original.display.settings.commentary == originalCommentary
    check original.clicker.findPages("Original").len > 0
    let extra = folder.start(@options & switches[1])
    check extra.display.settings.commentary == extraCommentary
    check extra.clicker.findPages("Extra").len > 0
    check folder.start(@options & switches[1]).display.settings.commentary == noCommentary

  test "does not turn on again what the player has turned off":
    let folder = newFolder()
    newGameStore(folder).library.bringSounds("Mine", olderGame)
    for (clicks, isOn) in {@options & switches[0]: true, @options & switches[0]: false,
                           @options: false}:
      check (crowdSounds in folder.start(clicks).display.settings.preferences) == isOn

  test "can be gone, and then nothing can be turned on":
    let folder = newFolder()
    newGameStore(folder).library.bringSounds("Mine", olderGame)
    removeDir(folder / "data")
    let start = folder.start(@options)
    for switch in switches: check not start.clicker.has(switch)
