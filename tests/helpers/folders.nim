## The folder with the files of the original, and folders for what the tests write.

import std/[exitprocs, os, strutils, tables, tempfiles]
import zippy/ziparchives
import io/[bytes, game_files]
import world/[game_library, game_store]
from ../invented/invented_game import isInvented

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

proc bringGame*(folder, gameFolder: string) =
  ## Let the player, whose files are in a folder, have imported those of a game. Nothing happens if
  ## there are none, or if they have a database already. The many photos of the original are left
  ## out, as no test looks at them.
  let library = newGameStore(folder).library
  if library.listDatabases.len > 0 or openGameFiles(gameFolder).missingFiles.len > 0: return
  const name = "1997-98"
  discard library.duplicate(Collection(folder: gameFolder), name)
  library.bringComments(name, gameFolder)
  if gameFolder.isInvented: library.bringPhotos(name, gameFolder)

proc zipFolder*(folder, zip: string; inner = "") =
  ## Make a ZIP file with all files of a folder, which are in an `inner` folder there.
  var files: Table[string, string]
  for path in walkDirRec(folder, relative = true):
    files[(inner / path).replace('\\', '/')] = readFile(folder / path)
  writeFile(zip, createZipArchive(files))

const (sectorSize, firstList) = (2048, 19) ## of an ISO file

func pad(data: string): string = data & '\0'.repeat(-data.len and (sectorSize - 1))
  ## Data to the end of a sector.

func widen(name: string; isLong: bool): string =
  ## Long names have two bytes for each letter.
  result = ""
  for letter in name: result.add (if isLong: "\0" & letter else: $letter)

func toLine(name: string; sector, size: int; isFolder: bool): string =
  ## A line in the list of a folder.
  result = '\0'.repeat(33) & name
  if result.len mod 2 == 1: result.add '\0'
  result[0] = char(result.len)
  result.write(2, uint32(sector))
  result.write(10, uint32(size))
  result[25] = char(ord(isFolder) * 2)
  result[32] = char(name.len)

func toList(lines: openArray[string]): string =
  ## No line goes across the end of a sector.
  result = ""
  for line in lines:
    if result.len mod sectorSize + line.len > sectorSize: result = result.pad
    result.add line
  result = result.pad

func toVolume(outermost: string; isLong: bool): string =
  ## What says where the outermost folder is.
  result = '\0'.repeat(sectorSize)
  result[0 .. 5] = (if isLong: "\2" else: "\1") & "CD001"
  if isLong: result[88 .. 90] = "%/E"
  result[156 .. 189] = outermost

proc isoFolder*(folder, iso, inner: string; hasLongNames = false) =
  ## Make an ISO file with the files right in a folder, which are in an `inner` folder there. With
  ## long names, the short ones say something else.
  var files: seq[string]
  for kind, path in walkDir(folder):
    if kind == pcFile: files.add path
  let kinds = if hasLongNames: @[false, true] else: @[false]
  let listSize = (files.len * 80 div sectorSize + 2) * sectorSize
  let firstFile = firstList + kinds.len * (1 + listSize div sectorSize)
  var (volumes, lists, data) = ("", "", "")
  for isLong in kinds:
    let outermost = firstList + lists.len div sectorSize
    let around = @[toLine("\0", outermost, sectorSize, true),
                   toLine("\1", outermost, sectorSize, true)]
    volumes.add around[0].toVolume(isLong)
    lists.add toList(around & toLine(inner.widen(isLong), outermost + 1, listSize, true))
    var (lines, sector) = (around, firstFile)
    for i, path in files:
      let (name, size) = (path.extractFilename, int(path.getFileSize))
      let shown = if hasLongNames and not isLong: "FILE" & $i else: name
      lines.add toLine((shown & ";1").widen(isLong), sector, size, false)
      sector += (size + sectorSize - 1) div sectorSize
    lists.add lines.toList.alignLeft(listSize, '\0')
  for path in files: data.add readFile(path).pad
  writeFile(iso, ('\0'.repeat(16 * sectorSize) & volumes & pad("\xFFCD001"))
    .alignLeft(firstList * sectorSize, '\0') & lists & data)

func withWholeSectors*(iso: string; mode = '\1'): string =
  ## The same CD with all bytes of its sectors, as in an IMG file. There are two kinds of sectors.
  const wholeSize = 2352
  let head = '\0' & '\xFF'.repeat(10) & "\0\0\2\0" & mode & (if mode == '\2': "-subhead" else: "")
  result = newStringOfCap(iso.len div sectorSize * wholeSize)
  for start in countup(0, iso.high, sectorSize):
    result.add (head & iso[start ..< start + sectorSize]).alignLeft(wholeSize, '\xEE')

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
