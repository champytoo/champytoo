## The game in progress, kept beside the player's own saves in case it ends without being saved.
##
## In a quiet moment, between two steps of a day or before the main menu opens, a copy of the world
## is taken. A file is written now and then, and when the program ends. Among the saved games it is
## one more to choose from.
##
## It belongs to the slot of the game. If that holds another save by now the autosave is not
## offered, as saving it would replace that.

import std/[monotimes, options, os, times]
import ../../io/[counts, sealed_files, stored_values]
import ../../sim/[calendar, football_year]
import ../../ui/[languages, start_menu]
import ../../world/[game_store, saved_games, worlds]

type
  Kept = object
    ## Where the game is, as far as its world does not say so.
    slot: int ## a `SlotNumber`
    name: string ## of the slot
    today*: Date
    step: DayStep ## that comes next
    saved: Option[int] ## the mark of the player's own save
  Autosave* = ref object
    path: string
    pause, interval: Duration
    copiedAt, writtenAt: MonoTime
    kept: Kept
    world*: World ## as it was then; none before there is a game

const
  signature = "ChampyToo game in progress\n"
  version = 1

proc newAutosave*(path: string; pause = initDuration(seconds = 2);
                  interval = initDuration(minutes = 5)): Autosave =
  ## Between two copies in the course of a day there is a pause, as each takes a moment, and between
  ## two files an interval.
  Autosave(path: path, pause: pause, interval: interval, writtenAt: getMonoTime())

proc write*(autosave: Autosave; store: GameStore) =
  ## Write the file, if there is a game.
  if autosave.world == nil: return
  autosave.writtenAt = getMonoTime() # also if it fails: the next try is after the interval
  autosave.kept.saved = store.markOfSaved(store.slot.get)
  let head = toStored(autosave.kept)
  var contents: string
  contents.putCount head.len
  contents.add head
  contents.add autosave.world.toSavedGame(autosave.kept.name)
  replaceFile(autosave.path, seal(contents, signature, version))
  store.hasSaved = false

proc isCopyDue*(autosave: Autosave): bool =
  autosave.world == nil or getMonoTime() - autosave.copiedAt >= autosave.pause

proc copy*(autosave: Autosave; world: World; store: GameStore; step: DayStep) =
  ## Remember a quiet moment, and write the file if it is time to or if the player has just saved.
  if autosave.world == nil: autosave.world = World()
  autosave.world[] = world[]
  let slot = store.slot.get
  autosave.kept = Kept(slot: slot, name: store.nameOf(slot), today: world.game.today.get,
                       step: step)
  autosave.copiedAt = getMonoTime()
  if not (store.hasSaved or autosave.copiedAt - autosave.writtenAt >= autosave.interval): return
  try: autosave.write(store)
  except IOError, OSError: discard

proc open(autosave: Autosave): tuple[kept: Kept; rest: Cursor] =
  result.rest = Cursor(data: readFile(autosave.path).openSeal(signature, version))
  readStored(result.rest.takeBytes(result.rest.takeCount), result.kept)

proc find*(autosave: Autosave; store: GameStore): Option[Kept] =
  ## What the file has, if there is one that can be read and fits the player's own save.
  if not fileExists(autosave.path): return
  let kept = try: autosave.open.kept
             except SealError, StoredError: return
  if store.markOfSaved(SlotNumber(kept.slot)) == kept.saved: some(kept) else: none(Kept)

proc restore*(autosave: Autosave; world: World; store: GameStore): DayStep =
  ## Go on from the file, and return the step that comes next. Raises a `SavedGameError` if it is
  ## damaged.
  var (kept, rest) =
    try: autosave.open
    except SealError, StoredError: raise newException(SavedGameError, tr"The autosave is damaged.")
  world[] = readSavedGame(rest.takeBytes(rest.left))[]
  store.slot = some(SlotNumber(kept.slot))
  store.name(store.slot.get, kept.name)
  kept.step
