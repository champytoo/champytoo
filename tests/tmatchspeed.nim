## How fast a match goes that somebody watches, and how they change that.
##
## Needs nothing of the original.

import std/[options, sequtils, times]
import app/[exchange, photos, player_input, window_display]
import io/[comments_file, game_files]
import play/matches/match_show
import sim/random
import sim/matches/[contests, course]
import ui/[comments, display, draw_commands, lettering, page, running_match]
import invented_files, scripts, suites

const
  space = ' '.code
  usualMinute = passagesInMinute * 150 ## milliseconds
  tolerance = 25 ## The game looks at the clock every few milliseconds.
  longComment = 2400

type Watcher = object
  exchange: Exchange
  script: Script
  show: MatchShow

proc newWatcher(speed = normalSpeed): Watcher =
  let (exchange, script) = (newExchange(), newScript())
  let photos = newPhotos(openGameFiles(inventedFolder), Random(state: 1997))
  let display = newWindowDisplay(exchange, script, photos, readGameFonts().measure)
  display.matchSpeed = speed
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
    for (speed, name) in [(threefoldSpeed, "3x speed"), (sixfoldSpeed, "6x speed"),
                          (twelvefoldSpeed, "12x speed"), (normalSpeed, "Normal speed")]:
      watcher.script.press(space)
      discard watcher.playMinute
      check watcher.show.display.matchSpeed == speed
      check name in watcher.texts
      check abs(watcher.playMinute - usualMinute div speedUps[speed]) <= tolerance
      check name notin watcher.texts

  test "leaves nothing of its note behind":
    let lettering = readGameFonts().measure
    let (note, after) = (lettering.speedPage(threefoldSpeed, isOverOther = false),
                         lettering.withoutSpeed)
    let restored = after.strokes[0].part
    check note.strokes[0].part == restored
    for stroke in note.strokes:
      if stroke.kind != lineStroke: continue
      check restored.covers(stroke.x, stroke.y) and restored.covers(stroke.toX, stroke.toY)

  test "is at first what it was in the match before, and the page says so if it is not the usual":
    let watcher = newWatcher(sixfoldSpeed)
    watcher.show.beginPlay(Match())
    check abs(watcher.playMinute - usualMinute div 6) <= tolerance
    check "6x speed" in watcher.texts

  test "changes in the middle of a comment, whose rest goes at the new one":
    let watcher = newWatcher()
    watcher.show.beginPlay(Match())
    watcher.show.beginReport(Event(kind: kickOffEvent))
    watcher.script.press(space, initDuration(milliseconds = 600))
    let time = watcher.measure(proc () =
      var random = Random(state: 1)
      watcher.show.say(Match(), some(Comment(number: 5)), random))
    check abs(time - (600 + (longComment - 600) div 3)) <= tolerance

  test "does not hold the match up when it goes from the fastest back to the usual":
    let watcher = newWatcher(twelvefoldSpeed)
    watcher.show.beginPlay(Match())
    const half = passagesInMinute div 2
    discard watcher.playPassages(0 ..< half)
    watcher.script.press(space)
    check watcher.playPassages(half .. half) <= 150 * 2 + tolerance
