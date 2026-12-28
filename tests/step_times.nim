## How long each step of a day takes in a world, without the original.
##
##     tools/bin/nim c -r tests/step_times.nim [SNAPSHOT [DAYS]]
##
## Without a snapshot it takes a season that nobody plays. Steps that a world cannot do yet are left
## out, so the numbers are not those of a real season after some days. It counts the time of the
## processor, which other programs change less.

import std/[math, options, os, sequtils, strformat, strutils, times]
import host/[hosted_world, page_display]
import mode/football_year
import offices/[own_people, own_year_office]
import quiet_display, states
from player import close, computer

type
  Times = object
    count: int
    all, longest: float ## in seconds

const usualDays = 28

proc add(times: var Times; time: float) =
  inc times.count
  times.all += time
  times.longest = max(times.longest, time)

proc playDays(office: OwnYearOffice; count: int): array[DayStep, Times] =
  ## Play all steps of some days, but for those that nobody does yet.
  var days = 0
  office.goOnAfterStart(isSavedGame = true)
  result = default(array[DayStep, Times])
  while days < count:
    let step = office.nextStep.get
    let start = cpuTime()
    try:
      office.perform(step)
      result[step].add cpuTime() - start
    except UnfinishedStep: discard
    if step == talksGoOn: inc days # the last one that every day has
    office.goOn(step)

proc print(times: array[DayStep, Times]; days: int) =
  const milliseconds = 1000
  echo alignLeft("step", 24), align("times", 8), align("usually ms", 12), align("at most ms", 12)
  for step, time in times:
    if time.count == 0: continue
    let (usual, longest) = (time.all / float(time.count), time.longest)
    echo &"{$step:<24}{time.count:>8}{usual * milliseconds:>12.1f}{longest * milliseconds:>12.1f}"
  let all = times.mapIt(it.all).sum
  echo &"a day takes {all / float(days) * milliseconds:.1f} ms"

proc main() =
  let path = if paramCount() > 0: paramStr(1) else: seasonFolder / "1998-02"
  let days = if paramCount() > 1: parseInt(paramStr(2)) else: usualDays
  let player = restoreFrom(path)
  let world = player.computer.readWorld
  let display = newQuietDisplay(player.computer.newHostDisplay.lettering)
  newPeople(world, display).newYearOffice.playDays(days).print(days)
  player.close

main()
