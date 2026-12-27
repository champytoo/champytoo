## The game in progress, kept so that the next start of the program goes on with it.
##
## In a quiet moment, between two steps of a day or before the main menu opens, a copy of the world
## is taken. From then on the display writes down all that the player does. Both together lead to
## any page, also one in the middle of a step. A file is written now and then, and when the window
## is closed.
##
## It belongs to the player's last own save. If the slot holds another one by now the autosave is
## not used, or it would replace that.

import std/[monotimes, options, os, times]
import ../app/[journal, window_display]
import ../io/[counts, sealed_files, stored_values]
import ../sim/[football_year, manager_tables, search_criteria]
import ../ui/start_menu
import ../world/[game_store, saved_games, worlds]

type
  Whereabouts* = object
    ## Where a game is, as far as its world does not say so.
    slot*: int ## a `SlotNumber`
    name*: string ## of the slot
    step*: DayStep ## that comes next
    isMenuOpen*: bool ## although the step is another one
    hasSeenMenu*: bool ## the player, in this game
    display*: DisplayState
    lastSearch*: Option[Criteria]
    bestManagers*: seq[BestManager]
  Kept* = object
    ## What the file has.
    place*: Whereabouts
    notes*: seq[Note] ## of what the player has done since
    saved: Option[int] ## the mark of the player's own save
    program: string ## which one wrote it
  Autosave* = ref object
    path: string
    resumes: bool ## Does the player want to go on with it?
    pause, interval: Duration
    copiedAt, writtenAt: Option[MonoTime]
    place: Whereabouts
    world: World ## as it was then

const
  signature = "Championship Manager 97/98 game in progress\n"
  version = 1

proc newAutosave*(path: string; resumes = true; pause = initDuration(seconds = 2);
                  interval = initDuration(minutes = 5)): Autosave =
  ## Between two copies there is a pause, as each takes a moment, and between two files an interval.
  Autosave(path: path, resumes: resumes, pause: pause, interval: interval)

proc setAside*(autosave: Autosave) =
  ## Do not go on with it the next time. It is kept beside it until the next such time.
  if fileExists(autosave.path): moveFile(autosave.path, autosave.path & ".old")

proc isTime(last: Option[MonoTime]; wait: Duration): bool =
  last.isNone or getMonoTime() - last.get >= wait

proc describeProgram(): string =
  ## Another version may ask the player something else, so that the old answers do not fit.
  let file = getFileInfo(getAppFilename())
  $file.size & " bytes of " & $file.lastWriteTime.toUnix

proc write*(autosave: Autosave; store: GameStore; notes: seq[Note]) =
  ## Write the file, if there is a game.
  if autosave.world == nil: return
  let head = toStored(Kept(place: autosave.place, notes: notes, saved: store.markOfSaved,
                           program: describeProgram()))
  var contents: string
  contents.putCount head.len
  contents.add head
  contents.add autosave.world.toSavedGame(autosave.place.name)
  replaceFile(autosave.path, seal(contents, signature, version))
  autosave.writtenAt = some(getMonoTime())
  store.hasSaved = false

proc isCopyDue*(autosave: Autosave): bool = autosave.copiedAt.isTime(autosave.pause)

proc copy*(autosave: Autosave; world: World; store: GameStore; place: sink Whereabouts) =
  ## Remember a quiet moment, and write the file if it is time to or if the player has just saved.
  if autosave.world == nil: autosave.world = World()
  autosave.world[] = world[]
  autosave.place = place
  autosave.copiedAt = some(getMonoTime())
  if not (store.hasSaved or autosave.writtenAt.isTime(autosave.interval)): return
  try: autosave.write(store, @[])
  except IOError, OSError: autosave.writtenAt = autosave.copiedAt # try again after the interval

proc read(autosave: Autosave): tuple[kept: Kept, world: World] =
  var contents = Cursor(data: readFile(autosave.path).openSeal(signature, version))
  readStored(contents.takeBytes(contents.takeCount), result.kept)
  result.world = readSavedGame(contents.takeBytes(contents.left))

proc restore*(autosave: Autosave; world: World; store: GameStore): Option[Kept] =
  ## Go on from the file, if the player wants to and there is one that fits their last own save.
  if not autosave.resumes: autosave.setAside
  if not fileExists(autosave.path): return
  let (kept, before) =
    try: autosave.read
    except SealError, StoredError, SavedGameError:
      autosave.setAside
      return
  store.slot = some(SlotNumber(kept.place.slot))
  if store.markOfSaved != kept.saved:
    store.slot = none(SlotNumber)
    return
  store.name(store.slot.get, kept.place.name)
  store.bestManagers = kept.place.bestManagers
  world[] = before[]
  (autosave.world, autosave.place) = (before, kept.place)
  result = some(kept)
  if kept.program != describeProgram(): result.get.notes = @[]
