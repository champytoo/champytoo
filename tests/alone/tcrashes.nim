## What is left behind when the program ends in a way that nobody wanted. This program starts itself
## again for that, and the second one fails in many ways.

import std/[os, osproc, sequtils, strtabs, strutils, tables, times]
import zippy/ziparchives
import helpers/[displays, suites]
import app/[crashes, game_session, playing, problems, sdl, shown_game, window,
            window_display]
import io/[game_files, sealed_files]
import sim/random
import ui/[display, lettering, list_pages, menus, notices, page, page_parts]
from helpers/folders import newFolder

# --- The program that fails ---

type
  Way = enum
    ## How it fails.
    readsNothing, readsNothingInWindow, readsNothingInOtherThread, fillsStack,
      fillsStackInWriter, givesUp, wantsTooMuch,
    raises, raisesInWindow, raisesInOtherThread, neverEnds, isLeft
  TestGame = ref object of ShownGame
  Node = ref object
    next: Node
    number: int

const
  wayVariable = "CHAMPYTOO_FAILS"
  elsewhere = {readsNothingInWindow, raisesInWindow, readsNothingInOtherThread, raisesInOtherThread,
    fillsStackInWriter} ## than in the thread of the game

method typedNames(shown: TestGame): seq[string] = @["Jo Bloggs"]

proc read(node: Node): int {.noinline.} = node.next.number

proc goDown(depth: int): int {.noinline.} =
  ## Never come back.
  var filler {.volatile.}: array[100, int]
  filler[depth mod 100] = depth
  if depth < 0: 0 else: goDown(depth + 1) + filler[(depth * 7) mod 100]

proc compute(start: int) {.noinline.} =
  ## Never come back either, and let nobody notice.
  var number {.volatile.} = start
  while number != 0: number = number or 1

proc abort() {.importc, header: "<stdlib.h>".}

proc fail(way: Way) {.gcsafe.} =
  case way
  of readsNothing, readsNothingInWindow, readsNothingInOtherThread: echo Node().read
  of fillsStack: echo goDown(0)
  of fillsStackInWriter:
    var writer = FileWriter(prepare: coverThread)
    writer.write("autosave", proc (): seq[string] = @[$goDown(0)])
    writer.finish
  of givesUp: abort()
  of wantsTooMuch: outOfMemHook()
  of raises, raisesInWindow, raisesInOtherThread:
    raise newException(IOError, "cannot open: /Users/somebody/a file")
  of neverEnds: compute(1)
  of isLeft: discard

proc failInThread(way: Way) {.thread.} =
  coverThread()
  fail(way)

proc playUntilFailure(way: Way): Ending =
  ## Show one page, fail there or in the window, and return why it ended.
  let window = new GameWindow
  window[].open("test", readGameFonts())
  if way in {neverEnds, isLeft}: # The player closes the window, and is not patient.
    for _ in 1 .. 2:
      var event: Event
      event.`type` = EVENT_QUIT
      discard pushEvent(event)
  let session = startSession(openGameFiles(newFolder()), Random(state: 1),
                             proc (display: WindowDisplay) {.gcsafe.} =
    var page = newPage(display.lettering)
    page.addTitle("The Last Page Of Jo Bloggs")
    display.game = TestGame()
    display.show(page)
    if way notin elsewhere: fail(way)
    discard display.ask)
  if way in {readsNothingInWindow, raisesInWindow, fillsStackInWriter}: fail(way)
  if way in {readsNothingInOtherThread, raisesInOtherThread}:
    var thread: Thread[Way]
    createThread(thread, failInThread, way)
    joinThread(thread)
  result = window.play(session)
  if way == neverEnds: session.reportIfStuck(patience = initDuration(seconds = 1))

if existsEnv(wayVariable):
  putEnv("SDL_VIDEO_DRIVER", "dummy")
  putEnv("SDL_RENDER_DRIVER", "software")
  beginReports(getCurrentDir(), getCurrentDir() / "autosave")
  try:
    let ending = playUntilFailure(parseEnum[Way](getEnv(wayVariable)))
    if ending.reason == failed: keepReport(ending.message, ending.origin)
  except IOError as problem: keepReport(problem.msg, problem.findOrigin)
  quit(QuitSuccess)

# --- What it leaves behind ---

type Remains = object
  code: int ## that it ended with
  folder: string
  report: seq[string] ## the lines of it

proc findReports(folder, ending: string): seq[string] =
  toSeq(walkFiles(folder / "problem-*" & ending))

proc letFail(way: Way; folder = newFolder()): Remains =
  ## Start the program that fails so.
  let environment = newStringTable({wayVariable: $way})
  for name, value in envPairs(): environment[name] = value
  let process = startProcess(getAppFilename(), workingDir = folder, args = ["none of the suites::"],
                             env = environment, options = {poStdErrToStdOut})
  result = Remains(code: process.waitForExit, folder: folder)
  process.close
  let reports = findReports(folder, ".txt")
  if reports.len > 0: result.report = readFile(reports[^1]).splitLines

func countPlaces(line: string): int = line.count(" 0x") + line.count("+0x")

suite "a program that crashes":
  for way in readsNothing .. wantsTooMuch:
    test "leaves a report when it " & $way:
      let remains = letFail(way)
      check remains.code notin [QuitSuccess, QuitFailure] # but what the system ends it with
      require remains.report.len == 8
      check remains.report[0] == "ChampyToo " & version & ", " & build
      check remains.report[1].endsWith(" seconds")
      check remains.report[1].startsWith(now().format("yyyy-MM-dd "))
      check remains.report[2].startsWith("System: ")
      check remains.report[2].endsWith(", " & hostCPU)
      check remains.report[3].startsWith("Window: ")
      check "software" in remains.report[3]
      check remains.report[6].count(" at ") == 1
      check remains.report[6].countPlaces > (if way in {fillsStack, fillsStackInWriter}: 30 else: 3)
      if way notin elsewhere: # There the page may not be shown yet.
        check remains.report[4] == "Page: The Last Page Of (a manager)"
        check remains.report[5] == "Day in the game: none"

suite "a program with an error":
  test "leaves a report without the names of folders":
    for way in raises .. raisesInOtherThread:
      let remains = letFail(way)
      check remains.code == (if way == raisesInOtherThread: QuitFailure else: QuitSuccess)
      require remains.report.len == 9
      check remains.report[6] == "cannot open: (a path)"
      check remains.report[7].startsWith("IOError, called from ")
      check remains.report[7].countPlaces > 3

  test "leaves one without a folder whose page was open":
    let page = pickPage(readGameFonts().measure, PickView(
      title: "Import", path: "/Users/somebody", pages: Pages(shown: 1, count: 1)))
    check page.opening.screen.withoutPaths == "Import (a path)"

  test "leaves one when it was still computing, and says where":
    let remains = letFail(neverEnds)
    check remains.code == QuitSuccess
    require remains.report.len == 8
    check remains.report[6].startsWith("Still computing after ")
    check " seconds at 0x" in remains.report[6]
    check remains.report[6].countPlaces > 3

  test "leaves none when the player has only closed it":
    check letFail(isLeft).report.len == 0

# --- At the next start ---

proc startAgain(folder: string): seq[string] =
  ## Every word that the player reads before the first menu.
  beginReports(folder, folder / "autosave")
  let display = newReader([doneTarget])
  display.tellReports
  result = @[]
  for page in display.seen:
    for stroke in page.strokes:
      if stroke.kind == textStroke: result.add stroke.text

proc unpack(pack: string): Table[string, string] =
  ## What the names of the files in it have.
  let reader = openZipArchive(pack)
  defer: reader.close
  result = initTable[string, string]()
  for name in reader.walkFiles: result[name] = reader.extractFile(name)

suite "the start after a program that failed":
  test "tells of it once, with one file to send along":
    let folder = newFolder()
    writeFile(folder / "autosave", "the game")
    discard letFail(readsNothing, folder)
    let path = findReports(folder, ".txt")[0]
    let report = readFile(path)
    let words = startAgain(folder)
    let packs = findReports(folder, ".zip")
    require packs.len == 1
    check packs[0].extractFilename & "." in words
    check "stopped" in words
    check unpack(packs[0]) == {path.extractFilename: report, "autosave": "the game"}.toTable
    check startAgain(folder).len == 0
    check findReports(folder, ".zip") == packs # The player may still want to send it.

  test "says something else when the player had closed it":
    let folder = newFolder()
    beginReports(folder, folder / "autosave")
    keepStuck(initDuration(minutes = 1), Places())
    let words = startAgain(folder)
    check "busy" in words and "stopped" notin words

  test "says nothing when all was well":
    check startAgain(newFolder()).len == 0

  test "says how to reach a folder that the device hides":
    for (folder, isHidden) in {"Android/data/champytoo/files": true, "/home/me/champytoo": false}:
      let text = tellReport("problem.zip", folder, wasStuck = false, needsComputer = isHidden).text
      check ("to a computer" in text) == isHidden

  test "keeps the last few reports":
    let folder = newFolder()
    for ending in [".txt", ".zip"]:
      for day in 10 .. 17: writeFile(folder / "problem-202701" & $day & "-120000" & ending, "")
    writeFile(folder / "picture-20270110-120000.png", "")
    beginReports(folder, folder / "autosave")
    const dayAt = "problem-YYYYMM".len
    for ending in [".txt", ".zip"]:
      check findReports(folder, ending).mapIt(it.extractFilename[dayAt .. dayAt + 1]) ==
        ["13", "14", "15", "16", "17"]
    check fileExists(folder / "picture-20270110-120000.png")
