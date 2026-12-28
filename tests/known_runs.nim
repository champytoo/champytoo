## What the port did when a test held it against the original, so that the original has to play only
## when the port does something else than it did then.
##
## A `comparedTest` runs with the port alone first. All that would be compared with the
## original, from the memory at the start to that at the end, goes into one number. If a run with
## that number was held against the original before, and was the same, this one is right too. If
## not, the test runs again beside the original, which decides, and the number is kept if both are
## the same. So whatever changes in the port is compared, and nothing has to be recorded by hand.
##
## The numbers are in `work/compared/`. With `COMPARE_ALL=1` the original always plays.

import std/[exitprocs, os, strutils]
import original_saves/[addresses, original_memory]
import suites

type
  RunSum = array[2, uint64]
    ## The number of all that was noted so far. Two halves that are mixed in different ways.
  Stage = enum
    alone, besideOriginal, over
  Comparison* = object
    ## Of what one test does.
    path: string ## of the numbers that are known
    source: string ## of the test, and its name
    stage: Stage
    sumAlone: string ## or "" if the port did not get to the end
  UnknownRun* = object of CatchableError

const
  comparedFolder = currentSourcePath.parentDir.parentDir / "work" / "compared"
  mixers = [0x9E3779B97F4A7C15'u64, 0xC2B2AE3D27D4EB4F'u64]
  # What decides how the two are compared. If it changes, all is compared again.
  comparers = staticRead("comparison.nim") & staticRead("expected_differences.nim") &
    staticRead("leftovers.nim") & staticRead("lone_days.nim") & staticRead("mended_slips.nim") &
    staticRead("original_alone.nim") & staticRead("pairs.nim") & staticRead("world_days.nim")

var
  sum: RunSum
  runsAlone: bool

proc isAlone*(): bool = runsAlone
  ## Does the port run without the original now?

func mix(sum: var RunSum; word: uint64) =
  for i, half in sum.mpairs:
    half = (half xor word) * mixers[i]
    half = half xor (half shr 29)

proc note*(number: int) = sum.mix(cast[uint64](number))
  ## Note something that is compared with the original.

proc note*(text: string) =
  const wordSize = 8
  note(text.len)
  let whole = text.len div wordSize * wordSize
  for start in countup(0, whole - 1, wordSize):
    var word = 0'u64
    for i in 0 ..< wordSize: word = word or uint64(text[start + i]) shl (8 * i)
    sum.mix(word)
  for i in whole ..< text.len: sum.mix(uint64(text[i]))

proc note*(memory: OriginalMemory; address: Address; size: int) =
  ## The same with a stretch of memory.
  const wordSize = 8
  let words = memory.view(address, size div wordSize, uint64)
  for i in 0 ..< size div wordSize: sum.mix(words[i])
  note(memory.readBytes(address + uint32(size div wordSize * wordSize), size mod wordSize))

proc readSum(): string = sum[0].toHex & sum[1].toHex

proc isKnown(path: string): bool =
  fileExists(path) and readSum() in readFile(path).splitLines

proc keepSum(path: string) =
  createDir(path.parentDir)
  let file = open(path, fmAppend)
  defer: file.close
  file.write(readSum() & "\n") # in one piece, as others may do the same

proc begin(comparison: Comparison) =
  sum = default(RunSum)
  runsAlone = comparison.stage == alone
  note(comparers)
  note(comparison.source)

proc newComparison*(name, source, test: string): Comparison =
  ## For a test in the file with this name and this text. Two tests of a file have different numbers
  ## in any case. If not, a port that forgets what makes the second one special would be right.
  result = Comparison(path: comparedFolder / name & ".txt", source: source & test,
                      stage: if existsEnv("COMPARE_ALL"): besideOriginal else: alone)
  result.begin

func goesOn*(comparison: Comparison): bool = comparison.stage != over
  ## Is the test to run, once more?

proc goBesideOriginal(comparison: var Comparison) =
  comparison.stage = besideOriginal
  comparison.begin

proc finish*(comparison: var Comparison; isRight: bool) =
  ## A run is over, and all its own checks were right or not. A wrong one lets the test fail in any
  ## case.
  let isKnown = comparison.path.isKnown
  if comparison.stage == alone and isRight and not isKnown:
    comparison.sumAlone = readSum()
    comparison.goBesideOriginal
    return
  if comparison.stage == besideOriginal and isRight:
    if comparison.sumAlone notin ["", readSum()]:
      raise newException(UnknownRun, "alone the port does something else than beside the original")
    if not isKnown: keepSum(comparison.path)
  comparison.stage = over
  runsAlone = false

proc canFail*(comparison: var Comparison): bool =
  ## Something was raised. If the port is alone, the original is to show what is wrong.
  result = comparison.stage != alone
  if not result: comparison.goBesideOriginal

template comparedTest*(what: string; body: untyped) =
  ## A test in which the port is held against the original, unless exactly the same was before.
  bind finish, getProgramResult, goesOn, newComparison, splitFile
  const
    (file, _, _) = instantiationInfo(fullPaths = true)
    source = staticRead(file)
  test(what):
    var comparison = newComparison(file.splitFile.name, source, what)
    while comparison.goesOn:
      try:
        body
        comparison.finish(testStatusIMPL == TestStatus.OK and getProgramResult() == QuitSuccess)
      except CatchableError, Defect:
        if comparison.canFail: raise
