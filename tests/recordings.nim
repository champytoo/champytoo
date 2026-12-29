## What the original did in whole seasons, day by day, so that a world can be held against it
## without playing the original again. `tests/world_beside.nim` writes them: after each day on
## which both were the same, it keeps the marks of the world.

import std/[options, os, strutils]
import invented/invented_game
import io/[sealed_files, stored_values]
import marks
import world/[guests, worlds]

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
  recordingFolder* = currentSourcePath.parentDir / "recordings"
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
