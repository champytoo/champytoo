## The program's time: the player's clock, or one that only moves when looked at.

import std/[monotimes, strutils, times]

type Clock* = object
  start: Time ## when the program started, in the player's own time zone
  passed: Duration ## since then, at the last look
  case followsPlayer: bool
  of true: began: MonoTime
  of false: timePerLook: Duration ## the same each time, so that a run can be repeated

const
  usualStep = initDuration(milliseconds = 5)
  ticksPerSecond = 18.2065

proc newPlayersClock*(): Clock =
  ## A clock that shows the same time as the player's.
  let now = getTime()
  Clock(start: now + initDuration(seconds = now.local.utcOffset * -1), followsPlayer: true,
        began: getMonoTime())

func newRepeatableClock*(start: Time): Clock =
  ## A clock that starts at `start` and moves by the same step at every look.
  Clock(start: start, followsPlayer: false, timePerLook: usualStep)

func setStep*(clock: var Clock; timePerLook: Duration) =
  ## Let a repeatable clock run faster or slower.
  clock.timePerLook = timePerLook

func `$`*(clock: Clock): string =
  ## When the program started and how long ago that is, for `continueFrom`.
  $clock.start.toUnix & " " & $clock.passed.inNanoseconds

proc continueFrom*(clock: var Clock; description: string) =
  ## Go on from the time of another clock.
  let numbers = description.split
  clock.start = fromUnix(numbers[0].parseBiggestInt)
  clock.passed = initDuration(nanoseconds = numbers[1].parseBiggestInt)
  if clock.followsPlayer: clock.began = getMonoTime() - clock.passed

proc look*(clock: var Clock) =
  ## Move the clock on.
  clock.passed = if clock.followsPlayer: getMonoTime() - clock.began
                 else: clock.passed + clock.timePerLook

proc date*(clock: Clock): DateTime =
  ## The date and time at the last look.
  (clock.start + clock.passed).utc

proc ticks*(clock: Clock): uint32 =
  ## The time of day at the last look, in the ticks that the BIOS counts.
  let midnight = initDuration(days = clock.start.toUnix div 86400)
  let sinceMidnight = clock.start - fromUnix(0) - midnight + clock.passed
  uint32(float(sinceMidnight.inMilliseconds) / 1000 * ticksPerSecond)
