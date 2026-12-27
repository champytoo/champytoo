## The program's folder: the game's own files, under a second folder for what it writes.
##
## The game's folder is only ever read. A file opened for writing is copied to the other folder
## first, and from then on that copy is the file.

import std/[algorithm, options, os, strutils, tables]

type
  Disk* = object
    writtenFolder*: string
    gameFiles: Table[string, string] ## the path of each file by its name in lower case
  OpenMode* = enum
    reading, changing, creating
  FileOrigin* = enum
    fromStart, fromHere, fromEnd
  DiskFile* = ref object
    ## An open file, or the console, whose `file` is nil.
    name*, path: string
    mode*: OpenMode
    file: File
    lastAction: LastAction
  LastAction = enum
    neither, read, written

const devices = ["nul", "con"] ## DOS keeps these names for its null device and the console

func nameOf(dosPath: string): string =
  ## The file's name in lower case, without the drive and the folders: the program only has one.
  dosPath[dosPath.rfind({'\\', '/', ':'}) + 1 .. ^1].toLowerAscii

proc newDisk*(gameFolder, writtenFolder: string): Disk =
  ## The program's folder. Both folders must exist.
  result.writtenFolder = writtenFolder
  for kind, path in walkDir(gameFolder):
    if kind in {pcFile, pcLinkToFile}:
      result.gameFiles[path.extractFilename.toLowerAscii] = path

func writtenPath(disk: Disk; dosPath: string): string =
  ## Where the program's own version of a file is, or would be.
  disk.writtenFolder / nameOf(dosPath)

proc findPath*(disk: Disk; dosPath: string): Option[string] =
  ## The file the program gets when it reads `dosPath`.
  let written = disk.writtenPath(dosPath)
  if fileExists(written): some(written)
  elif nameOf(dosPath) in disk.gameFiles: some(disk.gameFiles[nameOf(dosPath)])
  else: none(string)

func isDevice(name: string): bool = nameOf(name) in devices

func isConsole*(file: DiskFile): bool =
  ## Is it the console, and not a file?
  nameOf(file.name) == "con"

proc open*(disk: Disk; dosPath: string; mode: OpenMode): Option[DiskFile] =
  ## Open a file or a device. Without a mode of `creating`, it has to be there.
  if dosPath.isDevice: return some(DiskFile(name: dosPath))
  let written = disk.writtenPath(dosPath)
  let existing = disk.findPath(dosPath)
  if mode != creating and existing.isNone: return none(DiskFile)
  if mode == changing and existing.get != written: copyFile(existing.get, written)
  let path = if mode == reading: existing.get else: written
  let fileMode = case mode
    of reading: fmRead
    of changing: fmReadWriteExisting
    of creating: fmReadWrite
  some DiskFile(name: dosPath, path: path, mode: mode,
                file: open(path, fileMode, bufSize = 0))

proc prepare(file: DiskFile; action: LastAction) =
  ## C files need a seek between reading and writing.
  if file.lastAction != action: file.file.setFilePos(0, fspCur)
  file.lastAction = action

proc read*(file: DiskFile; size: Natural): string =
  ## The next `size` bytes, or as many as there are.
  if file.file == nil or size == 0: return ""
  file.prepare(LastAction.read)
  result = newString(size)
  result.setLen file.file.readBuffer(addr result[0], size)

proc write*(file: DiskFile; data: string) =
  ## Write `data` at the place the file is at.
  if file.file == nil: return
  file.prepare(written)
  file.file.write(data)

proc seek*(file: DiskFile; distance: int; origin: FileOrigin): int64 =
  ## Move to another place, and return it.
  if file.file == nil: return 0
  file.file.setFilePos(distance, case origin
    of fromStart: fspSet
    of fromHere: fspCur
    of fromEnd: fspEnd)
  file.file.getFilePos

proc position*(file: DiskFile): int64 =
  ## The place the file is at.
  if file.file == nil: 0 else: file.file.getFilePos

proc cut*(file: DiskFile) =
  ## End the file at the place it is at.
  if file.file == nil: return
  let size = file.file.getFilePos
  file.file.close
  writeFile(file.path, readFile(file.path)[0 ..< size])
  file.file = open(file.path, fmReadWriteExisting, bufSize = 0)
  file.file.setFilePos(0, fspEnd)

proc close*(file: DiskFile) =
  if file.file != nil: file.file.close
  file.file = nil

proc delete*(disk: Disk; dosPath: string): bool =
  ## Delete the program's own version of a file; true if there was one.
  result = fileExists(disk.writtenPath(dosPath))
  if result: removeFile(disk.writtenPath(dosPath))

proc writtenFiles*(disk: Disk): seq[string] =
  ## The names of all files that the program has written.
  for kind, path in walkDir(disk.writtenFolder, relative = true):
    if kind == pcFile: result.add path
  result.sort

proc readWritten*(disk: Disk; name: string): string =
  ## The contents of a file that the program has written.
  readFile(disk.writtenFolder / name)

proc replaceWritten*(disk: Disk; name, contents: string) =
  ## Give the program a file that it has written before.
  writeFile(disk.writtenFolder / name, contents)
