## Files of ChampyToo's own: what kind they are, whether they are whole, packing them, and writing
## them while the game goes on.

import std/[os, strutils, tables, typedthreads]
import zippy
import bytes

# --- Packing ---
# Data made shorter, with the zippy library.
#
# That has no limit for what it unpacks, and somebody can make a small file that fills all memory.
# So its routine for unpacking becomes a part of this module, where it finds a `setLen` with one.

const
  mostUnpacked = 1 shl 29 ## in bytes; the largest games need less than a tenth of it
  headSize = 2 ## what the format has in front of the packed data

func setLen(text: var string; length: int) =
  if length > mostUnpacked: raise newException(ZippyError, "too much is packed in it")
  system.setLen(text, length)

include zippy/inflate

func pack*(data: string): string =
  {.cast(noSideEffect).}: # it draws a random number, but only for another format than this
    compress(data, BestSpeed, dfZlib)

func unpack*(data: string; start = headSize; size = 0): string =
  ## The data as they were. Raises a `StoredError` if they were not packed so. What others have
  ## packed may have no head, and then begins at the `start`. If the `size` of the data is known,
  ## they get their room at once: zippy makes it twice as large as what it has so far.
  result = newStringOfCap(2 * size)
  if data.len <= start: raise newException(StoredError, "there is nothing in it")
  try: result.inflate(cast[ptr UncheckedArray[uint8]](addr data[0]), data.len, start)
  except ZippyError as error: raise newException(StoredError, error.msg)

func takeUnpacked*(cursor: var Cursor; length: int): string =
  ## What was packed in parts, each with its size in front, and has this length in all.
  if length > mostUnpacked: raise newException(StoredError, "too much is packed in it")
  result = newStringOfCap(length)
  while result.len < length: result.add unpack(cursor.takeBytes(cursor.takeCount))

# --- Seals ---
# They say what kind of file it is, of which version, and whether all of it is there.

type
  SealProblem* = enum
    noSuchFile, laterVersion, damaged
  SealError* = object of CatchableError
    ## The file is not what it should be.
    problem*: SealProblem

const unfinished = ".new" ## behind the name of a file that is still being written

const firstChecksum = 0xCBF29CE484222325'u64

func addTo(checksum: var uint64; data: string) =
  const factor = 0x100000001B3'u64
  for letter in data: checksum = (checksum xor uint64(ord(letter))) * factor

func checksum*(parts: varargs[string]): uint64 =
  ## A number that is another one if anything in the data is (FNV-1a).
  result = firstChecksum
  for part in parts: result.addTo(part)

proc checksumOfFile*(path: string): uint64 =
  ## The same for what is in a file, of which only a part at a time takes memory.
  result = firstChecksum
  let file = open(path)
  defer: file.close
  var part = newString(100_000)
  while (let count = file.readChars(part); count > 0):
    part.setLen(count)
    result.addTo(part)

func seal*(parts: sink seq[string]; signature: string; version: int): seq[string] =
  ## Put in front of the contents of a file what is needed to know them again. Large ones come in
  ## parts, and stay so: together they would need the same room once more.
  var head = signature
  head.putCount version
  let start = head.len
  head.setLen(start + sizeof(uint64))
  head.write(start, checksum(parts))
  result = move parts
  result.insert(head)

func seal*(contents, signature: string; version: int): string =
  @[contents].seal(signature, version).join

func fail(problem: SealProblem) {.noreturn.} =
  raise (ref SealError)(msg: "a file is no good: " & $problem, problem: problem)

func openStart*(data, signature: string; version: int): tuple[sum: uint64; contents: Cursor] =
  ## The checksum, and the contents from their beginning on, if they are of no later version. The
  ## data can end before the file does, as nobody looks whether all of it is there.
  if not data.startsWith(signature): fail(noSuchFile)
  result.contents = Cursor(data: data, at: signature.len)
  try:
    if result.contents.takeCount > version: fail(laterVersion)
    result.sum = result.contents.takeNumber(uint64)
  except StoredError: fail(damaged)

func openSeal*(data, signature: string; version: int): string =
  ## The contents, if they are whole and of no later version.
  var (sum, contents) = data.openStart(signature, version)
  result = contents.takeBytes(contents.left)
  if checksum(result) != sum: fail(damaged)

proc readStart*(path: string; size: int): string =
  ## The first bytes of a file, or all if there are not so many. Raises an `IOError` if nobody may
  ## read it.
  let file = open(path)
  defer: file.close
  result = newString(size)
  result.setLen(file.readChars(result))

proc replaceFile*(path: string; parts: varargs[string]) =
  ## Write a file. What was there stays until all of it is written.
  block:
    let file = open(path & unfinished, fmWrite)
    defer: file.close
    for part in parts: file.write part
  moveFile(path & unfinished, path)

# --- Writing beside the game ---
# To pack a large game and to write its file can take a second. A thread of its own does that, from
# data that nobody else changes. It writes one file at a time.

type
  MakeParts* = proc (): seq[string] {.gcsafe.} ## Makes what a file is to have.
  Prepare* = proc () {.nimcall, gcsafe.}
  FileTask = ref object
    prepare: Prepare
    path: string
    makeParts: MakeParts
    problem: string ## why it could not be written, or ""
  FileWriter* = object
    prepare*: Prepare ## what each thread has to do first, if anything
    task: FileTask ## none if nobody waits for its end
    thread: Thread[FileTask]
    problems: Table[string, string] ## of the files whose last try went wrong, by their paths

proc tryToWrite(task: FileTask) =
  task.problem = ""
  try:
    replaceFile(task.path, task.makeParts())
    task.makeParts = nil # so that nothing keeps the data any longer
  except IOError, OSError: task.problem = getCurrentExceptionMsg()

proc work(task: FileTask) {.thread.} =
  if task.prepare != nil: task.prepare()
  task.tryToWrite

proc finish*(writer: var FileWriter) =
  ## Wait until the last file is written. If that went wrong, try it once more, as the reason may be
  ## gone by now: another program may have used the file.
  if writer.task == nil: return
  joinThread(writer.thread)
  let task = move writer.task
  if task.problem != "": task.tryToWrite
  if task.problem == "": writer.problems.del(task.path)
  else: writer.problems[task.path] = task.problem

proc write*(writer: var FileWriter; path: sink string; makeParts: MakeParts) =
  ## Begin to write a file, as soon as the last one is written.
  writer.finish
  writer.task = FileTask(prepare: writer.prepare, path: path, makeParts: makeParts)
  createThread(writer.thread, work, writer.task)

proc takeProblem*(writer: var FileWriter; path: sink string): string =
  ## Why this file could not be written, as far as that is known by now, or "". It is told once.
  if writer.task != nil and not writer.thread.running: writer.finish
  discard writer.problems.pop(path, result)
