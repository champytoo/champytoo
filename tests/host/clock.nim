## The program's time: a clock that only moves when looked at, so that a run can be repeated.

import std/[strutils, times]

type Clock* = object
  start: Time ## when the program started, in the player's own time zone
  passed: Duration ## since then, at the last look
  timePerLook: Duration ## the same each time

const
  usualStep = initDuration(milliseconds = 5)
  ticksPerSecond = 18.2065

func newRepeatableClock*(start: Time): Clock =
  ## A clock that starts at `start` and moves by the same step at every look.
  Clock(start: start, timePerLook: usualStep)

func setStep*(clock: var Clock; timePerLook: Duration) =
  ## Let the clock run faster or slower.
  clock.timePerLook = timePerLook

func `$`*(clock: Clock): string =
  ## When the program started and how long ago that is, for `continueFrom`.
  $clock.start.toUnix & " " & $clock.passed.inNanoseconds

proc continueFrom*(clock: var Clock; description: string) =
  ## Go on from the time of another clock.
  let numbers = description.split
  clock.start = fromUnix(numbers[0].parseBiggestInt)
  clock.passed = initDuration(nanoseconds = numbers[1].parseBiggestInt)

proc look*(clock: var Clock) =
  ## Move the clock on.
  clock.passed += clock.timePerLook

proc date*(clock: Clock): DateTime =
  ## The date and time at the last look.
  (clock.start + clock.passed).utc

proc ticks*(clock: Clock): uint32 =
  ## The time of day at the last look, in the ticks that the BIOS counts.
  let midnight = initDuration(days = clock.start.toUnix div 86400)
  let sinceMidnight = clock.start - fromUnix(0) - midnight + clock.passed
  uint32(float(sinceMidnight.inMilliseconds) / 1000 * ticksPerSecond)
