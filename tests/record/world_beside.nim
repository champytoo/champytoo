## A game that a world has created and plays, beside the same one in the original alone.
##
##     tools/bin/nim c -r tests/record/world_beside.nim LEAGUES [DAYS]   # england-scotland 31
##     tools/bin/nim c -r tests/record/world_beside.nim LEAGUES 31 steps # what differs in a day?
##
## Nobody plays, and both begin with the same luck. After each day they have to be the same, or even
## after each of its steps, and the program ends with the first difference. It keeps both at the
## start of each month, or each day with `steps`, in `work/beside`, and goes on with the latest one
## the next time.
##
## Without `steps`, the days on which both were the same are recorded in `tests/recordings`. With
## these `tests/beside/trecordings.nim` plays the seasons again in seconds, without the original.
##
## It also plays an invented game, if `CM9798` is a folder with one and the original's program:
## `tests/alone/tinventedseason.nim` tells how, and replays the recording.

import std/[algorithm, options, os, posix, sequtils, strutils]
import helpers/[lone_days, new_worlds, pairs, recordings, world_days]
import host/[addresses, computer]
import original_saves/original_memory
import ui/pictures
import world/game_store
import world/worlds except Player
from helpers/folders import gameFolder
from invented/invented_game import isInvented

const
  besideFolder = currentSourcePath.parentDir.parentDir.parentDir / "work" / "beside"
  inventedPrefix = "invented-"
  luck = usualLuck ## of every new game
  usualDays = 31

proc keepPages(days: WorldDays; folder: string) =
  ## Store what each of them shows, a byte for each point, to see what differs.
  for (name, computer) in [("hosted", days.hosted), ("own", days.screen)]:
    writeFile(folder / name & ".page", computer.memory.readBytes(pagePixelsAt, sizeof(Picture)))

proc keep(days: WorldDays; folder: string) =
  let path = folder / days.world.game.today.get.nameOf
  days.save(path)
  days.world.save("beside", path & ".save")

proc begin(folder: string; leagues: set[Country]): Beside =
  let saved = toSeq(walkFiles(folder / "*.save")).sorted
  if saved.len == 0:
    return newWorldDays(NewGame(leagues: leagues, luck: luck)).beginGame
  newWorldDays(saved[^1].changeFileExt(""), created = restore(saved[^1])).goOnWithDays

proc openRecording(path: string; leagues: set[Country]; today: Option[Date]): Recording =
  ## What there is until today.
  if not fileExists(path): return newRecording(leagues, luck, gameFolder)
  result = readRecording(path)
  if not result.isOf(gameFolder): raise newException(ValueError, "it is of another invented game")
  result.cutAt(today.get)

proc main() =
  discard alarm(0) # the limit on how long tests may take, as three seasons take half an hour
  let game = if gameFolder.isInvented: inventedPrefix & paramStr(1) else: paramStr(1)
  let folder = besideFolder / game
  createDir(folder)
  var leagues: set[Country]
  for name in paramStr(1).split('-'): leagues.incl parseEnum[Country](name)
  let beside = begin(folder, leagues)
  let world = beside.days.world
  let path = (if gameFolder.isInvented: inventedRecordings else: recordingFolder) / paramStr(1)
  var recording = openRecording(path, leagues, world.game.today)
  let seesSteps = paramCount() > 2
  for number in 1 .. (if paramCount() > 1: parseInt(paramStr(2)) else: usualDays):
    try: beside.playDay(seesSteps, proc () = recording.add(world))
    except Mismatch:
      beside.days.keepPages(folder)
      raise
    let today = world.game.today.get
    echo today.nameOf
    if seesSteps or today.day == 1: beside.days.keep(folder)
    if today.day == 1 and not seesSteps: recording.write(path)
  if not seesSteps: recording.write(path)
  beside.days.close

main()
