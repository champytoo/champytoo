## The folder with the files of the original, and folders for what the tests write.

import std/[exitprocs, os, strutils, tempfiles]

when defined(posix):
  from std/posix import Pid, kill

const
  folderPrefix = "champytoo-"
  homeVariable* = when defined(windows): "USERPROFILE" else: "HOME"
    ## What names the player's own folder in the environment.

let
  root = currentSourcePath.parentDir.parentDir.parentDir
  gameFolder* = getEnv("CM9798", root / "cm9798-official")

proc isRunning(process: int): bool =
  ## Windows does not say, and then its folders stay.
  when defined(posix): kill(Pid(process), 0) == 0
  else: true

proc removeAbandonedFolders() =
  ## Remove those of programs that were stopped before their end. Each is named after its program.
  for folder in walkDirs(getTempDir() / folderPrefix & "*"):
    try:
      let process = folder.extractFilename[folderPrefix.len .. ^1].split('-')[0].parseInt
      if not process.isRunning: removeDir(folder)
    except ValueError, OSError: discard # not such a folder, or another test removes it right now

removeAbandonedFolders()

proc newFolder*(): string =
  ## A new empty folder, until the test program ends.
  let folder = createTempDir(folderPrefix & $getCurrentProcessId() & "-", "")
  addExitProc(proc () = removeDir(folder)) # which keeps the name: by then global variables are gone
  folder

proc putUnreadable*(path: string) =
  ## Put a file somewhere that cannot be read. On Windows few people may make a link without an aim,
  ## so there it is one with nothing in it.
  when defined(windows): writeFile(path, "")
  else: createSymlink(path & " is not here", path)
