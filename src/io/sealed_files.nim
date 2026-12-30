## Files of the port's own: what kind they are, whether they are whole, and packing them.

import std/[os, strutils]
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

func unpack*(data: string): string =
  ## The data as they were. Raises a `StoredError` if they were not packed so.
  result = ""
  if data.len <= headSize: raise newException(StoredError, "there is nothing in it")
  try: result.inflate(cast[ptr UncheckedArray[uint8]](addr data[0]), data.len, headSize)
  except ZippyError as error: raise newException(StoredError, error.msg)

# --- Seals ---
# They say what kind of file it is, of which version, and whether all of it is there.

type
  SealProblem* = enum
    noSuchFile, laterVersion, damaged
  SealError* = object of CatchableError
    ## The file is not what it should be.
    problem*: SealProblem

const unfinished = ".new" ## behind the name of a file that is still being written

func checksum*(data: string): uint64 =
  ## A number that is another one if anything in the data is (FNV-1a).
  const (start, factor) = (0xCBF29CE484222325'u64, 0x100000001B3'u64)
  result = start
  for letter in data: result = (result xor uint64(ord(letter))) * factor

func seal*(contents, signature: string; version: int): string =
  ## Put in front of the contents what is needed to know them again.
  result = signature
  result.putCount version
  let start = result.len
  result.setLen(start + sizeof(uint64))
  result.write(start, checksum(contents))
  result.add contents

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

proc replaceFile*(path, data: string) =
  ## Write a file. What was there stays until all of it is written.
  writeFile(path & unfinished, data)
  moveFile(path & unfinished, path)
