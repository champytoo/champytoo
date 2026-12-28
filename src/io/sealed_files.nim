## Files of the port's own: what kind they are, of which version, and whether all of it is there.

import std/os
import bytes, counts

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

func versionOf*(data, signature: string): int =
  ## The version of a file whose seal has been opened.
  var cursor = Cursor(data: data, at: signature.len)
  cursor.takeCount

func openSeal*(data, signature: string; version: int): string =
  ## The contents, if they are whole and of no later version.
  if data.len < signature.len or data[0 ..< signature.len] != signature: fail(noSuchFile)
  var cursor = Cursor(data: data, at: signature.len)
  result = ""
  try:
    if cursor.takeCount > version: fail(laterVersion)
    let expected = cursor.takeBytes(sizeof(uint64)).read(0, uint64)
    result = cursor.takeBytes(cursor.left)
    if checksum(result) != expected: fail(damaged)
  except StoredError: fail(damaged)

proc replaceFile*(path, data: string) =
  ## Write a file. What was there stays until all of it is written.
  writeFile(path & unfinished, data)
  moveFile(path & unfinished, path)
