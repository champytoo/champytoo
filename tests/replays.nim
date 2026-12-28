## Seasons that were recorded beside the original, played again by the port alone.

import std/[os, strutils]
import io/[game_files, official_files]
import lone_days, quiet_display, recordings
import mode/football_year
import offices/doors
import ui/game_fonts
import world/[creation, worlds]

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
                              readOfficial: openOfficial(gameFolder), mistakes: allMistakes))
  let display = newQuietDisplay(openGameFiles(gameFolder).readGameFonts.measure)
  let office = world.newOldOffice(display, newDoors())
  office.goOnAfterStart(isSavedGame = false)
  var reading = recording.read
  while not reading.isOver:
    let today = world.game.today.get.nameOf
    var differences: seq[string]
    office.playDay(world, proc () =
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
