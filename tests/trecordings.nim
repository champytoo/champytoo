## Whole seasons of worlds without the original, held against recordings of what it did in them. All
## are played at the same time.

import std/[os, strutils]
import io/[game_files, official_files]
import lone_days, new_games, quiet_display, recordings, suites
import mode/football_year
import offices/doors
import ui/game_fonts
import world/[creation, worlds]
from beside import nameOf
from player import gameFolder

const mostShown = 12 ## of what is not the same

type Replay = object
  file: string
  gameFolder: string
  problem: string ## what was not the same, or went wrong

proc play(recording: Recording; gameFolder: string) =
  ## Play the days of a recording again. Only the first one that is not the same is of interest, as
  ## those after it follow from it.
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
  try: readRecording(replay.file).play(replay.gameFolder)
  except Exception as problem: replay.problem = problem.msg

proc playAll(): seq[Replay] =
  for file in walkFiles(recordingFolder / "*"):
    result.add Replay(file: file, gameFolder: gameFolder)
  var threads = newSeq[Thread[ptr Replay]](result.len)
  for i, thread in threads.mpairs: createThread(thread, play, addr result[i])
  joinThreads(threads)

suite "a recorded season":
  let replays = playAll()
  for replay in replays:
    test "is played as by the original in " & replay.file.extractFilename:
      check replay.problem == ""
