## Keep the game in progress, and go on with it the next time the app starts.
##
## An autosave is a snapshot: the original's memory and the current game's files, some of which the
## original changes while it plays. It belongs to the player's last own save. If the folder holds
## another one by now, the autosave is not used, or it would replace that.

import std/[monotimes, options, os, times]
import ../host/[computer, current_game, disk, input, original, snapshot]

type Autosave* = object
  path: string
  savedAt: MonoTime
  playerSaved*: bool ## since the last autosave

const interval = initDuration(minutes = 5)

proc newAutosave*(path: string; now: MonoTime): Autosave =
  Autosave(path: path, savedAt: now)

proc isDue*(autosave: Autosave; computer: Computer; now: MonoTime): bool =
  ## Is this a good moment to save, and is it time to?
  computer.isPlaying and computer.input.interrupted.isNone and not computer.input.mouseWaiting and
    (autosave.playerSaved or now - autosave.savedAt >= interval)

proc save*(autosave: var Autosave; original: Original; now: MonoTime) =
  ## Save the game in place of the last autosave, which stays whole until this one is.
  autosave.savedAt = now # also if it fails: the next try is as late as the next autosave
  autosave.playerSaved = false
  let computer = original.computer
  if not computer.isPlaying: return
  let unfinished = autosave.path & ".new"
  computer.saveSnapshot(original.program, unfinished,
                        isWanted = proc (name: string): bool = computer.belongsToGame(name))
  moveFile(unfinished, autosave.path)

proc setAside*(autosave: Autosave) =
  ## Do not go on with this autosave the next time. It is kept beside it until the next such time.
  if fileExists(autosave.path): moveFile(autosave.path, autosave.path & ".old")

proc isUsable(autosave: Autosave; computer: Computer): bool =
  ## Is there an autosave that fits this version of the app and the player's last save?
  if not fileExists(autosave.path): return false
  try:
    let saved = findWritten(autosave.path, isPlayersSave)
    saved.isSome and saved.get.name in computer.disk.writtenFiles and
      saved.get.contents == computer.disk.readWritten(saved.get.name)
  except SnapshotError: false

proc restore*(autosave: Autosave; computer: Computer): bool =
  ## Make a new computer go on from the autosave; false if there is none to go on from. If it
  ## cannot be read, raises, but only once: the next start is without it.
  if not autosave.isUsable(computer): return false
  try: computer.restoreSnapshot(autosave.path)
  except CatchableError:
    autosave.setAside
    raise
  true
