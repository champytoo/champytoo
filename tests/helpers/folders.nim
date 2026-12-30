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
  gameFolder* = getEnv("CM9798", root / "cm9798")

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

type Access* = enum
  reading, writing

when defined(windows):
  proc changeAccess(path, change: string) =
    ## Windows has no such switch for a folder, but a tool that changes who may do what.
    doAssert execShellCmd("icacls " & quoteShell(path) & " " & change & " > nul") == 0, path

proc forbid*(path: string; access: Access) =
  ## From now on nobody may read a file or see what is in a folder, or nobody may write there. Use
  ## `allow` afterwards, or the folder cannot be removed.
  when defined(windows):
    const rights: array[Access, string] = ["(RD)", "(WD,AD)"] # to read, or to write and to add
    path.changeAccess("/deny *S-1-1-0:" & rights[access]) # that number is everybody
  else:
    path.setFilePermissions(if access == reading: {} else: {fpUserRead, fpUserExec})

proc allow*(path: string) =
  ## Everything is allowed again.
  when defined(windows): path.changeAccess("/remove:d *S-1-1-0")
  else: path.setFilePermissions({fpUserRead, fpUserWrite, fpUserExec})

proc putUnreadable*(path: string) =
  ## Put a file somewhere that cannot be read. On Windows few people may make a link without an aim,
  ## so there it is one with nothing in it.
  when defined(windows): writeFile(path, "")
  else: createSymlink(path & " is not here", path)
