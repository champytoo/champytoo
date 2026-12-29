## What the original did in whole seasons, day by day, and playing them again by the port alone.

import std/[options, os, strutils]
import displays, lone_days
import ../invented/invented_game
import io/[game_files, sealed_files, stored_values]
import play/doors
import play/days/football_year
import sim/[lists, name_book]
import ui/lettering
import world/[creation, guests, worlds]

# --- Marks ---
# Small numbers that stand for all that is in a world: one for each kind of value, such as the
# wages of all players. If anything of that kind is another, so is the number, but for one time in
# 256. What differs in a game soon makes other things differ too, so it is still found a day or two
# later.

type Mark* = uint8

func addPlaces(places: var seq[string]; shape: Shape; name: string) =
  case shape.kind
  of wholeNumber, fraction, words, choice, choices: places.add name
  of maybe, row: # how many there are, and what they are
    places.add name & (if shape.kind == row: ".len" else: "?")
    places.addPlaces(shape.parts[0], if shape.kind == row: name & "[]" else: name)
  of group:
    for i, part in shape.parts: places.addPlaces(part, name & "." & shape.names[i])

func listPlaces*(): seq[string] =
  ## What each mark stands for, such as `.game.players.items[].wage`.
  result.addPlaces(shapeOf(World()[]), "")

func countPlaces[T](kind: typedesc[T]): int =
  ## How many marks a type has.
  var places: seq[string]
  places.addPlaces(shapeOf(default(T)), "")
  places.len

func mix(mark: var uint64; number: uint64) =
  mark = (mark xor number) * 0x9E3779B97F4A7C15'u64
  mark = mark xor (mark shr 29)

func mix[T](marks: var seq[uint64]; place: var int; value: T)

func mixItems[T](marks: var seq[uint64]; place: var int; items: openArray[T]) =
  ## All items have the same marks.
  const size = countPlaces(T)
  let first = place
  for item in items:
    place = first
    marks.mix(place, item)
  place = first + size

func mix[T](marks: var seq[uint64]; place: var int; value: T) =
  ## Change the marks for a value, from this place on, and go to the place behind them. It goes
  ## through the value in the same order as `addPlaces` through its shape.
  when T is NameBook: marks.mix(place, value.names)
  elif isByEnum(T) or T is (object and not (List | Option)) or T is tuple:
    when T is array:
      for item in value: marks.mix(place, item)
    else:
      for field in fields(value): marks.mix(place, field)
  elif T is List: marks.mix(place, value.items)
  elif T is Option:
    mix(marks[place], uint64(value.isSome))
    inc place
    if value.isSome: marks.mixItems(place, [value.get])
    else: marks.mixItems(place, default(array[0, typeof(value.get)]))
  elif T is seq | array:
    # The original has fewer places for competitions, and so have the recorded games.
    let count = when T is array: (if value.len == mostCompetitions: mostInOriginal else: value.len)
                else: value.len
    mix(marks[place], uint64(count))
    inc place
    marks.mixItems(place, value.toOpenArray(low(value), low(value) + count - 1))
  else:
    when T is string:
      mix(marks[place], uint64(value.len))
      for letter in value: mix(marks[place], uint64(ord(letter)))
    elif T is float: # the last digits may be others where another compiler reckons
      mix(marks[place], uint64(cast[uint32](float32(value))))
    elif T is set:
      for item in value: mix(marks[place], uint64(ord(item)))
      mix(marks[place], uint64(value.card))
    else: mix(marks[place], cast[uint64](int64(value)))
    inc place

func markAll*(world: World): seq[Mark] =
  ## The marks of a world, in the order of `listPlaces`.
  const count = countPlaces(typeof(World()[]))
  var marks = newSeq[uint64](count)
  var place = 0
  marks.mix(place, world[])
  result = @[]
  for mark in marks: result.add Mark(mark shr 56)

# --- Recordings ---
# What the original did in whole seasons, day by day, so that a world can be held against it
# without playing the original again. `tests/world_beside.nim` writes them: after each day on
# which both were the same, it keeps the marks of the world.

type
  RecordedDay = object
    date: Date
    changes: seq[int] ## of the marks since the day before: which bits are others
  Recording* = object
    leagues*: set[Country]
    luck*: Random ## with which the game was created
    invented: string ## which invented game it was, or "" for that of the original's files
    places: seq[string] ## what the marks stand for
    days: seq[RecordedDay]
  Reading* = object
    ## Going through a recording.
    recording: Recording
    day: int ## that comes next
    marks: seq[Mark] ## of the day before
    known: seq[int] ## where the marks of today's worlds are in the recording; below 0 for none

const
  recordingFolder* = currentSourcePath.parentDir.parentDir / "recordings"
  removed* = @[".game.priceLevel"] ## kinds of values that worlds had when seasons were recorded
  renamed = [("whim", "personality"), ("clubTune", "clubAdaptation"),
             ("nationalTune", "nationalAdaptation")] ## since then
  inventedRecordings* = recordingFolder / "invented" ## of the game that `tests/invented` writes

proc newRecording*(leagues: set[Country]; luck: Random; gameFolder: string): Recording =
  Recording(leagues: leagues, luck: luck, invented: gameFolder.readNote, places: listPlaces())

proc isOf*(recording: Recording; gameFolder: string): bool =
  ## Was it made with the same files?
  recording.invented == gameFolder.readNote

func apply(marks: var seq[Mark]; day: RecordedDay) =
  for i, change in day.changes: marks[i] = marks[i] xor Mark(change)

func marksAtEnd(recording: Recording): seq[Mark] =
  result.setLen(recording.places.len)
  for day in recording.days: result.apply(day)

func markRecorded(world: World): seq[Mark] =
  ## The marks of a world, as if no report led to those who were made up for its match. When the
  ## first recordings were made, none did.
  var links: seq[tuple[report: int; side: MatchSide; shirt: int; player: PlayerId]]
  for number, report in world.reports:
    for side, names in report.names:
      for shirt, name in names:
        if name.player.isSome and world.isGuest(name.player.get):
          links.add (number, side, int(shirt), name.player.get)
  for link in links: world.reports[link.report].names[link.side][link.shirt].player = none(PlayerId)
  result = world.markAll
  for link in links:
    world.reports[link.report].names[link.side][link.shirt].player = some(link.player)

func add*(recording: var Recording; world: World) =
  ## Record what a world is like today.
  let (before, now) = (recording.marksAtEnd, world.markRecorded)
  var day = RecordedDay(date: world.game.today.get)
  for i, mark in now: day.changes.add int(mark xor before[i])
  recording.days.add day

func len*(recording: Recording): int = recording.days.len

func cutAt*(recording: var Recording; date: Date) =
  ## Forget this day and those after it.
  for i, day in recording.days:
    if day.date == date:
      recording.days.setLen(i)
      return

proc write*(recording: Recording; path: string) = writeFile(path, pack(toStored(recording)))

func currentName(name: string): string =
  for (before, now) in renamed:
    if name == before: return now
  name

func currentPlace(place: string): string =
  ## What a place such as `.game.players.items[].wage` is called now.
  var parts = place.split('.')
  for part in parts.mitems:
    let name = part.strip(leading = false, chars = {'[', ']', '?'})
    part = name.currentName & part[name.len .. ^1]
  parts.join(".")

proc readRecording*(path: string): Recording =
  readStored(unpack(readFile(path)), result)
  for place in result.places.mitems: place = place.currentPlace

func findGone*(recording: Recording): seq[string] =
  ## The kinds of values that worlds had when it was made, and do not have any more.
  let places = listPlaces()
  result = @[]
  for place in recording.places:
    if place notin places: result.add place

func read*(recording: Recording): Reading =
  result = Reading(recording: recording)
  result.marks.setLen(recording.places.len)
  for place in listPlaces(): result.known.add recording.places.find(place)

func isOver*(reading: Reading): bool = reading.day == reading.recording.days.len

func findDifferences*(reading: var Reading; world: World): seq[string] =
  ## What is not as it was recorded for the next day. Nothing is said about values of a kind that
  ## worlds did not have then.
  let day {.cursor.} = reading.recording.days[reading.day]
  inc reading.day
  reading.marks.apply(day)
  if world.game.today.get != day.date: return @["the day"]
  let (places, now) = (listPlaces(), world.markRecorded)
  result = @[]
  for i, mark in now:
    let place = reading.known[i]
    if place >= 0 and reading.marks[place] != mark: result.add places[i]

# --- Replays ---
# Seasons that were recorded beside the original, played again by the port alone.

const mostShown = 12 ## of what is not the same

type Replay* = object
  file*: string
  gone*: seq[string] ## kinds of values that no day is compared by any more
  gameFolder*: string
  problem*: string ## what was not the same, or went wrong

proc play(recording: Recording; gameFolder: string) =
  ## Play the days of a recording again. Only the first one that is not the same is of interest, as
  ## those after it follow from it.
  if not recording.isOf(gameFolder):
    raise newException(ValueError, "the files of the game are not those that it was recorded with")
  let world = create(NewWorld(leagues: recording.leagues, random: recording.luck,
                              readOfficial: openOfficial(gameFolder), kept: pageBugs))
  let display = newQuietDisplay(readGameFonts().measure)
  let year = world.newFaithfulYear(display, newDoors())
  year.goOnAfterStart(isSavedGame = false)
  var reading = recording.read
  while not reading.isOver:
    let today = world.game.today.get.nameOf
    var differences: seq[string]
    year.playDay(world, proc () =
      world.putInOrder
      differences = reading.findDifferences(world))
    if differences.len > 0:
      raise newException(ValueError, today & ": " & $differences.len & " kinds of values differ: " &
        differences[0 ..< min(mostShown, differences.len)].join(", "))

proc play(replay: ptr Replay) {.thread.} =
  try:
    let recording = readRecording(replay.file)
    replay.gone = recording.findGone
    recording.play(replay.gameFolder)
  except Exception as problem: replay.problem = problem.msg

proc playAll*(folder, gameFolder: string): seq[Replay] =
  ## Play all recordings of a folder at the same time.
  for file in walkFiles(folder / "*"): result.add Replay(file: file, gameFolder: gameFolder)
  var threads = newSeq[Thread[ptr Replay]](result.len)
  for i, thread in threads.mpairs: createThread(thread, play, addr result[i])
  joinThreads(threads)
