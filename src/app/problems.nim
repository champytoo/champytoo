## When something goes wrong that nobody expected: a report for the player to send along, and a word
## on where it is.
##
## A report says where in the program it happened, as numbers. To keep the names of all routines at
## hand would make the game three times slower. `docs/CONTRIBUTING.md` says how to get names from
## them. It says nothing about the player. So it never has a path, as folders are often named after
## them.

import std/[algorithm, monotimes, options, os, strutils, sugar, tables, times]
import system/stacktraces
import zippy/ziparchives
import ../sim/calendar
import ../ui/display
import crashes, sdl
from ../ui/notices import tellReport

# --- What is known ---
# Facts are noted while all is well, as nobody can be asked for them when the program crashes.

type
  Fact* = enum
    systemFact, windowFact, pageFact, dayFact

const
  factNames: array[Fact, string] = ["System", "Window", "Page", "Day in the game"]
  heading = programName & " " & version & ", " & build & "\n"

var
  facts: array[Fact, Note]
  folder: Note ## of the reports; nothing is written before it is known
  autosave: Note ## the path of its file
  began: MonoTime
  utcOffset: int ## in seconds, to the west

proc noteFact*(fact: Fact; text: string) =
  ## From now on each report has this fact.
  var note = Note()
  for letter in text: note.add [if letter < ' ': ' ' else: letter]
  facts[fact] = note

proc addTime(note: var Note; gaps: array[5, string]) =
  ## Add the date and the time of now, with something between the numbers. Nim's own way to write
  ## them asks for memory.
  let seconds = getTime().toUnix.int - utcOffset
  let date = Date(year: 1970, month: 1, day: 1).daysLater(seconds div (24 * 60 * 60))
  for i, number in [date.year, date.month, date.day, seconds div (60 * 60) mod 24,
                    seconds div 60 mod 60, seconds mod 60]:
    if i > 0: note.add gaps[i - 1]
    note.addNumber(number, digits = 2)

proc addFacts(note: var Note) =
  ## Add what each report begins with.
  note.add heading
  note.addTime(["-", "-", " ", ":", ":"])
  note.add ", after "
  note.addNumber((getMonoTime() - began).inSeconds)
  note.add " seconds\n"
  for fact, known in facts:
    note.add factNames[fact]
    note.add ": "
    note.add known
    note.add "\n"

# --- System ---

when defined(windows):
  type VersionInfo = object
    size, major, minor, build, platform: uint32
    pack: array[128, uint16]
  proc getVersion(info: var VersionInfo): int32
      {.importc: "RtlGetVersion", stdcall, dynlib: "ntdll", discardable.}
elif defined(macosx):
  proc getSystemValue(name: cstring; value: ptr char; size: var csize_t; other: pointer;
                      otherSize: csize_t): cint
      {.importc: "sysctlbyname", header: "<sys/sysctl.h>", discardable.}
elif defined(android):
  proc getSystemValue(name: cstring; value: ptr char): cint
      {.importc: "__system_property_get", header: "<sys/system_properties.h>", discardable.}

proc describeSystem(): string =
  ## Which system it is, of which version, and on what kind of processor.
  var name = hostOS
  when defined(windows):
    var info = VersionInfo(size: uint32(sizeof(VersionInfo)))
    getVersion(info)
    name = "Windows " & [info.major, info.minor, info.build].join(".")
  elif defined(macosx):
    var value: array[64, char]
    var size = csize_t(value.high)
    getSystemValue("kern.osproductversion", addr value[0], size, nil, 0)
    name = "macOS " & $cast[cstring](addr value[0])
  elif defined(android):
    var release, model: array[92, char]
    getSystemValue("ro.build.version.release", addr release[0])
    getSystemValue("ro.product.model", addr model[0])
    name = "Android " & $cast[cstring](addr release[0]) & ", " & $cast[cstring](addr model[0])
  else:
    try:
      for line in lines("/etc/os-release"):
        if line.startsWith("PRETTY_NAME="): name = line.split('=', 1)[1].strip(chars = {'"'})
    except IOError: discard
  name & ", " & hostCPU

# --- Writing reports ---

const
  prefix = "problem-"
  stuckMark = "Still computing"
  mostKept = 5 ## reports

func withoutPaths*(text: string): string =
  ## A path ends at the end of its line or where a quotation does, as it can have spaces.
  result = ""
  var isInPath = false
  for i, letter in text:
    if isInPath: isInPath = letter notin {'\n', '"', '\''}
    elif letter in {'/', '\\'} and (i == 0 or text[i - 1] notin Letters + Digits) or
        letter in Letters and text.continuesWith(":\\", i + 1):
      isInPath = true
      result.add "(a path)"
    if not isInPath: result.add letter

proc beginReport(): auto =
  ## A new file with what is known.
  var path, note = Note()
  if not folder.isEmpty:
    path.add folder
    path.add prefix
    path.addTime(["", "", "-", "", ""])
    path.add ".txt"
  result = createFile(path)
  note.addFacts
  result.write note

proc keepReport*(message, origin: string) =
  ## Write a report of something that was raised.
  let file = beginReport()
  var note = Note()
  note.add message.withoutPaths & "\n" & origin & "\n"
  file.write note
  file.close

proc keepCrash(cause: Note; moment: Moment) {.nimcall, gcsafe, raises: [].} =
  ## Write one just before the program ends. What is most certain comes first, in case that the rest
  ## fails.
  let file = beginReport()
  for part in 1 .. 3:
    var note = Note()
    case part
    of 1: note.add cause
    of 2: note.add findPlace(moment)
    else:
      note.add findCallers(moment)
      note.add "\n"
    for target in [file, errorOutput]: target.write note
  file.close

proc keepStuck*(time: Duration; places: Places) =
  ## Write one because the player has closed the window while the game was computing for so long.
  let file = beginReport()
  var note = Note()
  note.add stuckMark & " after "
  note.addNumber(time.inSeconds)
  note.add " seconds"
  note.add places
  note.add "\n"
  file.write note
  file.close

proc noteCallers(most: cint): seq[cuintptr_t] {.nimcall, gcsafe, raises: [], tags: [], noinline.} =
  ## Nim keeps this with each exception.
  result = @[]
  for caller in findCallers().calls: result.add cuintptr_t(cast[uint](caller))

registerStackTraceOverrideGetProgramCounters(noteCallers)

proc findOrigin*(problem: ref Exception): string =
  ## Where in the program something was raised.
  var places = Places()
  for entry in problem.getStackTraceEntries: places.add cast[pointer](entry.programCounter)
  var note = Note()
  note.add places
  $problem.name & $note

proc keepUnhandled(message: string) {.nimcall, gcsafe.} =
  ## Write one before Nim ends the program, because a thread has raised something that nobody
  ## there has caught.
  let problem = getCurrentException()
  if problem != nil: keepReport(problem.msg, problem.findOrigin)
  else: keepReport(message, "in a thread")

# --- Telling the player ---

type ReportPack* = object
  ## Reports that the player has not heard of, in one file to send along.
  path*: string
  wasStuck*: bool ## The last one is about a game that was still computing.

proc listReports(ending: string): seq[string] =
  ## The oldest comes first.
  result = @[]
  for (kind, path) in walkDir($folder):
    let name = path.extractFilename
    if kind == pcFile and name.startsWith(prefix) and name.endsWith(ending): result.add path
  result.sort

proc packReports*(): Option[ReportPack] =
  ## Put these reports into one file. A copy of the autosave comes with them: it often leads back to
  ## what went wrong, and is replaced when the game goes on.
  let reports = listReports(".txt")
  if reports.len == 0: return none(ReportPack)
  var pack = ReportPack(path: reports[^1].changeFileExt("zip"))
  var files: OrderedTable[string, string]
  try:
    for path in reports:
      let report = readFile(path)
      files[path.extractFilename] = report
      pack.wasStuck = stuckMark in report
    if fileExists($autosave): files["autosave"] = readFile($autosave)
    writeFile(pack.path, createZipArchive(files))
  except IOError, OSError, ZippyError: pack.path = reports[^1] # then without the others
  some(pack)

func toMessage(pack: ReportPack): Message =
  ## What the player should know about it.
  let (folder, file) = pack.path.splitPath
  const device = "/storage/emulated/0/" ## A computer that is connected does not show this part.
  tellReport(file, folder.dup(removePrefix(device)), pack.wasStuck,
             needsComputer = folder.startsWith(device))

proc tellProblem*(problem: string; pack = none(ReportPack)) =
  ## Tell the player what is wrong when there is no window to do it in.
  var text = problem
  if pack.isSome: text.add "\n\n" & pack.get.toMessage.text.replace(" >", "\n\n")
  try: stderr.writeLine text
  except IOError: discard # a program with a window of its own has no such place on Windows
  discard showSimpleMessageBox(MESSAGEBOX_ERROR, programName, cstring(text), nil)

proc tellReports*(display: Display) =
  ## If something went wrong the last time, tell the player, and only once. There may have been no
  ## window for it then, and a console such as the Steam Deck does not show one of the system.
  let pack = packReports()
  if pack.isNone: return
  try: display.tell(pack.get.toMessage)
  except PlayerQuit: discard # The first menu comes now anyway.
  finally:
    for path in listReports(".txt"): discard tryRemoveFile(path) # The file to send stays.

# --- Beginning ---

proc beginReports*(reportFolder, autosavePath: string) =
  ## Write a report into this folder if anything goes wrong from now on. The last few of earlier
  ## times are kept.
  (began, utcOffset) = (getMonoTime(), now().utcOffset)
  noteFact(systemFact, describeSystem())
  (folder, autosave) = (Note(), Note())
  folder.add reportFolder.normalizePathEnd(trailingSep = true)
  autosave.add autosavePath
  listenForCrashes(keepCrash)
  onUnhandledException = keepUnhandled
  for ending in [".txt", ".zip"]:
    let reports = listReports(ending)
    for path in reports[0 ..< max(0, reports.len - mostKept)]: discard tryRemoveFile(path)
