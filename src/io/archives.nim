## ZIP files, and files with what is on a CD. The program can look into them as if they were
## folders, and only ever reads them. A path can lead into one: `games/cm2.zip/CM2/TMDATA.DB1`. If
## there is a CD in a ZIP file, the path goes on into that: `games/cm2.zip/cm2.iso/TMDATA.DB1`.
##
## The library zippy unpacks the files of a ZIP file. It could also read the list of them, but then
## it has no limit for what it unpacks, and does not say how large a file is.

import std/[options, os, sequtils, sets, strutils, tables, tempfiles, times, unicode]
from std/memfiles import close
import zippy/[common, crc]
import bytes, sealed_files

type
  TellProgress* = proc (part: float) {.gcsafe.}
    ## Is called again and again while something takes its time, with how much of it is done: from 0
    ## to 1.
  ArchiveKind* = enum
    zipArchive, isoArchive, imgArchive
  Cd = ref object
    ## All sectors of a CD.
    file: File
    path: string ## of the file if it is only there until nobody looks into the archive any more
    sectorSize, headSize: int ## Some copies have more of each sector than its data.
  InnerFile = object
    start: int ## where it begins, in a ZIP file with a head of its own; for a CD its first sector
    size, packedSize: int
    isPacked: bool ## Some are only stored.
    checksum: uint32 ## A CD has none.
    cd: Cd ## the one in a ZIP file that it is on, or nil
  Archive = ref object
    path: string
    kind: ArchiveKind
    changed: Time
    cds: seq[Cd] ## that were packed in it
    files: Table[string, InnerFile] ## by their paths in it
    folders: Table[string, OrderedTable[string, bool]]
      ## The names in each folder, and whether they are folders too. The outermost one is "".

const
  endings: array[ArchiveKind, string] = [".zip", ".iso", ".img"]
  cdKinds = {isoArchive, imgArchive}

var
  lastOpened {.threadvar.}: Archive ## so that its list is not read again for each file
  cdFolder {.threadvar.}: string ## for CDs from ZIP files; "" for that of the system
  tellUnpacked {.threadvar.}: TellProgress ## none if nobody wants to know

proc fail(path: string) {.noreturn.} =
  raise newException(IOError, "this archive cannot be read: " & path)

proc readPart(file: File; start, size: int): string =
  ## Raises an `IOError` if the file has no such part.
  if start < 0 or size < 0 or size > file.getFileSize - start:
    raise newException(IOError, "the file ends too soon")
  result = newString(size)
  if size == 0: return
  file.setFilePos(start)
  if file.readChars(result) != size: raise newException(IOError, "the file ends too soon")

proc add(archive: Archive; name: string; file: InnerFile) =
  ## Put a file, or a folder with a `/` at its end, where it belongs. Some old programs write `\`.
  const macExtras = "__MACOSX" # a folder that a Mac adds, with nothing that others need
  let name = name.replace('\\', '/')
  let parts = name.split('/').filterIt(it notin ["", "."])
  if parts.len == 0 or ".." in parts or parts[0] == macExtras: return
  var folder = ""
  for i, part in parts:
    let isFolder = i < parts.high or name.endsWith('/')
    let known = addr archive.folders.mgetOrPut(folder)
    if isFolder or part notin known[]: known[][part] = isFolder
    folder = if folder == "": part else: folder & "/" & part
  if not name.endsWith('/'): archive.files[folder] = file

# --- ZIP files ---
# A list at the end says which files there are, and where.

const
  (endMark, listMark, fileMark) = ("PK\5\6", "PK\1\2", "PK\3\4")
  (endSize, headSize) = (22, 30)
  mostComment = 65_535 ## bytes behind the end of the list
  (largeListMark, largeEndMark, largeEndSize) = ("PK\6\6", "PK\6\7", 20)
  largeFacts = 1'u16 ## the kind of facts about a file that has the numbers without room elsewhere
  noRoom = int(high(uint32)) ## A number that says so stands elsewhere, with twice the width.
  (needsPassword, stored, deflated) = (1'u16, 0'u16, 8'u16)
  mostUnpacked = 1 shl 28 ## bytes of a file

proc takeLargeFacts(file: var InnerFile; more: string) =
  ## Some programs write all numbers in the way that is meant for very large files.
  var facts = Cursor(data: more)
  while facts.left > 0:
    let (kind, size) = (facts.takeNumber(uint16), int(facts.takeNumber(uint16)))
    var numbers = Cursor(data: facts.takeBytes(size))
    if kind != largeFacts: continue
    for number in [addr file.size, addr file.packedSize, addr file.start]:
      if number[] == noRoom: number[] = int(numbers.takeNumber(int64))

proc takeFile(archive: Archive; list: var Cursor) =
  ## The next one of the list.
  if list.takeBytes(listMark.len) != listMark: archive.path.fail
  discard list.takeBytes(4) # the versions that have made it and can read it
  let flags = list.takeNumber(uint16)
  let packing = list.takeNumber(uint16)
  if (flags and needsPassword) != 0 or packing notin [stored, deflated]: archive.path.fail
  discard list.takeBytes(4) # the time when it was changed
  var file = InnerFile(isPacked: packing == deflated, checksum: list.takeNumber(uint32))
  file.packedSize = int(list.takeNumber(uint32))
  file.size = int(list.takeNumber(uint32))
  let (nameSize, moreSize) = (list.takeNumber(uint16), list.takeNumber(uint16))
  let commentSize = list.takeNumber(uint16)
  discard list.takeBytes(8) # on which disk it is, and what kind of file
  file.start = int(list.takeNumber(uint32))
  let name = list.takeBytes(int(nameSize))
  file.takeLargeFacts(list.takeBytes(int(moreSize)))
  discard list.takeBytes(int(commentSize))
  archive.add(name, file)

proc findLargeList(file: File; endAt: int): tuple[count, size, start: int] =
  ## Where the list is if its numbers have no room at the end of the file, which begins there.
  var ending = Cursor(data: file.readPart(endAt - largeEndSize, largeEndSize))
  if ending.takeBytes(largeEndMark.len) != largeEndMark:
    raise newException(StoredError, "nothing says where the list is")
  discard ending.takeBytes(4) # the part of a ZIP file on several disks
  var facts = Cursor(data: file.readPart(int(ending.takeNumber(int64)), 56))
  if facts.takeBytes(largeListMark.len) != largeListMark:
    raise newException(StoredError, "nothing says where the list is")
  discard facts.takeBytes(28) # its own size, versions, and the parts on several disks
  result.count = int(facts.takeNumber(int64))
  result.size = int(facts.takeNumber(int64))
  result.start = int(facts.takeNumber(int64))

proc readZip(archive: Archive; file: File) =
  let endStart = max(0, int(file.getFileSize) - endSize - mostComment)
  let ending = file.readPart(endStart, int(file.getFileSize) - endStart)
  let mark = ending.rfind(endMark)
  if mark < 0: archive.path.fail
  var facts = Cursor(data: ending, at: mark)
  discard facts.takeBytes(endMark.len + 6) # the parts of a ZIP file on several disks
  var (count, size) = (int(facts.takeNumber(uint16)), int(facts.takeNumber(uint32)))
  var start = int(facts.takeNumber(uint32))
  if start == noRoom: (count, size, start) = file.findLargeList(endStart + mark)
  var list = Cursor(data: file.readPart(start, size))
  for _ in 1 .. count: archive.takeFile(list)

proc findStart(file: File; packed: InnerFile): int =
  ## Where the data of a file begin. Raises an `IOError` or a `StoredError` if they are not there.
  var head = Cursor(data: file.readPart(packed.start, headSize))
  if head.takeBytes(fileMark.len) != fileMark:
    raise newException(StoredError, "no file begins here")
  discard head.takeBytes(22) # what the list says too
  let (nameSize, moreSize) = (int(head.takeNumber(uint16)), int(head.takeNumber(uint16)))
  result = packed.start + headSize + nameSize + moreSize
  if packed.packedSize > file.getFileSize - result:
    raise newException(IOError, "the file ends too soon")

func check(packed: InnerFile; checksum: uint32) =
  if checksum != packed.checksum: raise newException(StoredError, "it has changed")

proc unzip(file: File; packed: InnerFile): string =
  ## One of the files. Raises an `IOError` or a `StoredError` if it is damaged.
  result = file.readPart(file.findStart(packed), packed.packedSize)
  if packed.isPacked: result = result.unpack(start = 0, size = min(packed.size, mostUnpacked))
  packed.check(result.crc32)

# --- CDs in ZIP files ---
# Not every device has room in its memory for all of a CD. So it is unpacked to a file, one part
# after the other. The library can only unpack to a text, and makes that longer when it is full. For
# this its routine becomes a part of this module, where it finds a `setLen` that writes the text to
# the file instead. Only the end of it stays, as what follows can repeat some of that.

const
  mostOnCds = 1 shl 30 ## bytes, for all CDs in a ZIP file
  farthest = 1 shl 15 ## bytes back that something can be repeated from
  mostAdded = 1 shl 16 ## before the routine asks for room again
  textSize = 1 shl 20

var unpacking {.threadvar.}: tuple[target: File; size, room: int]
  ## The file, how large it is going to be, and how much of that is still to come.

proc writeOut(text: string; size: int) =
  ## The first part of a text.
  unpacking.room -= size
  if unpacking.room < 0: raise newException(ZippyError, "more is packed in it than it says")
  if unpacking.target.writeChars(text, 0, size) != size: raise newException(IOError, "no room")
  if tellUnpacked != nil: tellUnpacked(1 - unpacking.room / unpacking.size)

proc keepEnd(text: var string; filled: int): int =
  ## Write out what is in the text, but for its end, which goes to the beginning. Returns how much
  ## is in the text now.
  if filled <= farthest: return filled
  text.writeOut(filled - farthest)
  moveMem(addr text[0], addr text[filled - farthest], farthest)
  farthest

template setLen(text: var string; length: int) {.dirty.} =
  ## `op` is what the routine calls the place of the next byte.
  if length == op: system.setLen(text, length) # All is unpacked.
  elif op + mostAdded > text.len: op = text.keepEnd(op)

include zippy/inflate

proc unpackTo(target: File; data: pointer; packed: InnerFile) =
  ## Write one of the files to the disk. Raises an `IOError` or a `StoredError` if it is damaged, or
  ## if the disk is full.
  if not packed.isPacked:
    if target.writeBuffer(data, packed.size) != packed.size: raise newException(IOError, "no room")
    return
  unpacking = (target, packed.size, packed.size)
  var text = newString(textSize)
  try:
    text.inflate(cast[ptr UncheckedArray[uint8]](data), packed.packedSize, pos = 0)
    text.writeOut(text.len)
  except ZippyError as error: raise newException(StoredError, error.msg)

proc unzipTo(target: File; path, archive: string; packed: InnerFile) =
  ## The same with a file of an archive, to a file with this path, which is closed then. The system
  ## reads only as much of both as is needed at a time.
  let file = open(archive)
  defer: file.close
  try:
    let start = file.findStart(packed)
    var data = memfiles.open(archive)
    defer: data.close
    target.unpackTo(cast[pointer](cast[int](data.mem) + start), packed)
  finally: target.close # Windows does not let it be looked through while it can be written to.
  var unpacked = memfiles.open(path)
  defer: unpacked.close
  packed.check(crc32(unpacked.mem, unpacked.size))

# --- CDs ---
# What is on a CD, sector by sector. An ISO file has only the data of each sector. An IMG file
# usually has all of its bytes, also those with which a drive finds the sector and mends errors.
#
# Each folder has a list of what is in it. Many CDs have all these lists twice: with short names in
# capitals, and with long ones, whose letters have two bytes.

type Listing = object
  ## Where the list of a folder is.
  path: string
  sector, size: int

const
  dataSize = 2048 ## of a sector
  wholeSize = 2352 ## of a sector with all of its bytes
  sectorMark = '\0' & '\xFF'.repeat(10) & '\0' ## at the beginning of such a sector
  modeAt = sectorMark.len + 3 ## where it says what kind it is, right in front of the data
  secondModeSize = 8 ## what sectors of the second kind have there too
  firstVolume = 16 ## the sector that says where the outermost folder is
  mostVolumes = 16
  (volumeMark, volumeEnd) = ("CD001", '\xFF')
  (shortNames, longNames) = ('\1', '\2') ## kinds of volumes
  longNameMarks = ["%/@", "%/C", "%/E"]
  (longNameAt, outermostAt) = (88, 156)
  (sectorAt, sizeAt, flagsAt, nameSizeAt, nameAt) = (2, 10, 25, 32, 33) ## in a line of a list
  folderFlag = 2'u8
  (itself, above) = ("\0", "\1") ## the names of the first two lines of each list
  mostListed = 1 shl 24 ## bytes for the list of a folder, far more than any CD needs

proc openCd(file: File): Cd =
  result = Cd(file: file, sectorSize: dataSize)
  let head = file.readPart(0, modeAt + 1)
  if not head.startsWith(sectorMark): return
  result.sectorSize = wholeSize
  result.headSize = head.len + (if head[modeAt] == '\2': secondModeSize else: 0)

proc readData(cd: Cd; sector, size: int): string =
  ## The data from a sector on. Raises an `IOError` if the CD has no such part.
  if cd.sectorSize == dataSize: return cd.file.readPart(sector * dataSize, size)
  let count = (size + dataSize - 1) div dataSize
  let sectors = cd.file.readPart(sector * cd.sectorSize, count * cd.sectorSize)
  result = newStringOfCap(size)
  for i in 0 ..< count:
    let start = i * cd.sectorSize + cd.headSize
    result.add sectors[start ..< start + min(dataSize, size - result.len)]

func nameLong(bytes: string): string =
  ## A name whose letters have two bytes, the higher one first.
  result = ""
  for i in countup(0, bytes.len - 2, 2):
    result.add Rune(ord(bytes[i]) shl 8 or ord(bytes[i + 1]))

func readListing(line, path: string): Listing =
  result = Listing(path: path)
  result.sector = int(line.read(sectorAt, uint32))
  result.size = int(line.read(sizeAt, uint32))

func readName(line: string; isLong: bool): string =
  ## The name in a line of a list, but "" for the folder itself and the one above. A file has its
  ## version behind its name, as in "GO.BAT;1".
  let bytes = line[nameAt ..< min(nameAt + ord(line[nameSizeAt]), line.len)]
  if bytes in [itself, above]: return ""
  result = (if isLong: bytes.nameLong else: bytes).split(';')[0]
  result.removeSuffix('.')

proc findOutermost(cd: Cd): tuple[listing: Listing; isLong: bool] =
  ## The outermost folder, with long names if the CD has them.
  result = (Listing(), false)
  var isFound = false
  for sector in firstVolume ..< firstVolume + mostVolumes:
    let volume = cd.readData(sector, dataSize)
    if volume[1 .. volumeMark.len] != volumeMark or volume[0] == volumeEnd: break
    let isLong = volume[0] == longNames and volume[longNameAt ..< longNameAt + 3] in longNameMarks
    if volume[0] == shortNames or isLong:
      result = (volume[outermostAt .. ^1].readListing(""), isLong)
      isFound = true
    if isLong: break
  if not isFound: raise newException(StoredError, "nothing says where its files are")

proc listFiles(cd: Cd): seq[tuple[path: string; file: InnerFile]] =
  ## All that is on a CD. The paths of folders have a `/` at their end.
  result = @[]
  let (outermost, isLong) = cd.findOutermost
  var (waiting, seen) = (@[outermost], [outermost.sector].toHashSet)
  while waiting.len > 0:
    let folder = waiting.pop
    if folder.size > mostListed: raise newException(StoredError, "a folder is too large")
    let list = cd.readData(folder.sector, folder.size)
    var at = 0
    while at < list.len:
      let size = ord(list[at])
      if size == 0: # The next line had no room in this sector.
        at = (at div dataSize + 1) * dataSize
        continue
      if size <= nameAt or at + size > list.len:
        raise newException(StoredError, "a line is cut off")
      let line = list[at ..< at + size]
      at += size
      let name = line.readName(isLong)
      if name == "": continue
      let found = line.readListing(folder.path & name)
      if (uint8(line[flagsAt]) and folderFlag) == 0:
        result.add (found.path, InnerFile(start: found.sector, size: found.size))
      elif not seen.containsOrIncl(found.sector):
        result.add (found.path & "/", InnerFile())
        waiting.add Listing(path: found.path & "/", sector: found.sector, size: found.size)

# --- All of them ---

func kindByName(path: string): Option[ArchiveKind] =
  result = none(ArchiveKind)
  for kind, ending in endings:
    if path.toLowerAscii.endsWith(ending): return some(kind)

func isCd(path: string): bool = path.kindByName.get(zipArchive) in cdKinds

proc openUnpacked(archive: Archive; packed: InnerFile): Cd =
  ## A CD in a ZIP file. Other systems than Windows can delete a file that is still open, and then
  ## it is gone as soon as the program ends, whatever happens.
  if cdFolder != "": createDir(cdFolder)
  let (target, path) = createTempFile("cd_", ".unpacked", cdFolder)
  var file: File = nil
  result = nil
  try:
    target.unzipTo(path, archive.path, packed)
    file = open(path)
    result = file.openCd
    result.path = path
  except IOError, OSError, StoredError:
    file.close
    raise
  finally: discard tryRemoveFile(path)

proc openCds(archive: Archive) =
  ## Turn each CD in a ZIP file into a folder with its name. It stays a file if it cannot be read,
  ## or if there is no room for it.
  var room = mostOnCds
  for path in toSeq(archive.files.keys).filterIt(it.isCd):
    let packed = archive.files[path]
    if packed.size > room: continue
    try:
      let cd = archive.openUnpacked(packed)
      room -= packed.size
      archive.cds.add cd
      for (inner, found) in cd.listFiles:
        var found = found
        found.cd = cd
        archive.add(path & "/" & inner, found)
      archive.files.del path
    except IOError, OSError, StoredError: discard

proc forgetArchive*() =
  ## Do this when nobody looks into archives any more, as a whole CD may have been unpacked.
  if lastOpened == nil: return
  for cd in lastOpened.cds:
    cd.file.close
    discard tryRemoveFile(cd.path)
  lastOpened = nil

proc unpackCdsIn*(folder: string; tell: TellProgress) =
  ## Where CDs from ZIP files are to be for so long. They can be larger than what fits into the
  ## folder that the system has for such things.
  (cdFolder, tellUnpacked) = (folder, tell)

proc openArchive(path: string): Archive =
  ## Raises an `IOError` if it cannot be read, or has files that need a password.
  result = nil
  try:
    let changed = path.getLastModificationTime
    if lastOpened != nil and (lastOpened.path, lastOpened.changed) == (path, changed):
      return lastOpened
    forgetArchive()
    result = Archive(path: path, kind: path.kindByName.get(zipArchive), changed: changed)
    let file = open(path)
    defer: file.close
    case result.kind
    of zipArchive:
      result.readZip(file)
      result.openCds
    of cdKinds:
      for (inner, found) in file.openCd.listFiles: result.add(inner, found)
    lastOpened = result
  except OSError, StoredError: path.fail

proc read(archive: Archive; name: string): string =
  ## A file in it. Raises an `IOError` if it is not there, or damaged.
  result = ""
  if name notin archive.files: archive.path.fail
  let inner = archive.files[name]
  if inner.cd != nil: return inner.cd.readData(inner.start, inner.size)
  let file = open(archive.path)
  defer: file.close
  case archive.kind
  of zipArchive:
    try: result = file.unzip(inner)
    except StoredError: archive.path.fail
  of cdKinds: result = file.openCd.readData(inner.start, inner.size)

# --- Folders and files anywhere ---
# On the disk, or in an archive.

type Place = tuple[archive, inner: string]
  ## A path into an archive, with the names in it behind each other. `archive` is "" for one that
  ## leads into none.

proc findPlace(path: string): Place =
  result = ("", "")
  let lower = path.toLowerAscii
  if not endings.anyIt(it in lower): return
  for archive in path.parentDirs:
    if archive.kindByName.isSome and fileExists(archive): # Some folders are called so too.
      return (archive, path[archive.len .. ^1].replace('\\', '/').strip(chars = {'/'}))

proc openIfPossible(archive: string): Archive =
  try: archive.openArchive except IOError: Archive()

iterator walkFolder*(folder: string): tuple[path: string; isFolder: bool] =
  ## What is in a folder: nothing if it cannot be read.
  let place = folder.findPlace
  if place.archive == "":
    for kind, path in walkDir(folder): yield (path, kind in {pcDir, pcLinkToDir})
  else:
    for name, isFolder in place.archive.openIfPossible.folders.getOrDefault(place.inner):
      yield (folder / name, isFolder)

proc hasFolder*(path: string): bool =
  ## Is there such a folder, or an archive?
  let place = path.findPlace
  if place.archive == "": dirExists(path)
  else: place.inner == "" or place.inner in place.archive.openIfPossible.folders

proc mayLookInto*(folder: string): bool =
  ## Does the system let the program see what is in a folder, or can the archive be read?
  let place = folder.findPlace
  try:
    if place.archive != "":
      let archive = place.archive.openArchive
      return place.inner == "" or place.inner in archive.folders
    for _ in walkDir(folder, checkDir = true): break
    true
  except IOError, OSError: false

proc findKind*(path: string): Option[ArchiveKind] =
  ## What kind of archive it is, also for a CD in a ZIP file. None if it is something else.
  let (archive, inner) = path.findPlace
  if archive != "" and (inner == "" or inner.isCd): path.kindByName else: none(ArchiveKind)

proc readAny*(path: string): string =
  ## What is in a file. Raises an `IOError` if it cannot be read.
  let place = path.findPlace
  if place.archive == "": readFile(path) else: place.archive.openArchive.read(place.inner)

proc sizeOfAny*(path: string): BiggestInt =
  ## How large it is. Raises an `OSError` if it is not there, but 0 for one that an archive lacks.
  let place = path.findPlace
  if place.archive == "": getFileSize(path)
  else: place.archive.openIfPossible.files.getOrDefault(place.inner).size

proc copyAny*(path, target: string) =
  ## Raises an `IOError` or an `OSError` if that is not possible.
  if path.findPlace.archive == "": copyFile(path, target) else: writeFile(target, path.readAny)
