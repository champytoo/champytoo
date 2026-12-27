## How long each step of a day takes in a world, without the original.
##
## Tell it the folder of a snapshot, or it takes a season that nobody plays. Steps that a world
## cannot do yet are left out, so the numbers are not those of a real season after some days.

import std/[monotimes, options, os, strformat, strutils, times]
import host/[hosted_world, page_display]
import mode/football_year
import offices/[own_people, own_year_office]
import states, ui/[display, page]
from player import close, computer

type
  QuietDisplay = ref object of Display ## Nobody looks at it.
  Times = object
    count: int
    all, longest: Duration

const daysToPlay = 28

method show(display: QuietDisplay; page: Page) = discard

method addNote(display: QuietDisplay; page: Page; area: Area) = discard

method isTold(display: QuietDisplay; message: Message): bool = false

proc add(times: var Times; time: Duration) =
  inc times.count
  times.all += time
  times.longest = max(times.longest, time)

proc playDays(office: OwnYearOffice): array[DayStep, Times] =
  ## Play all steps of some days, but for those that nobody does yet.
  var days = 0
  office.goOnAfterStart(isSavedGame = true)
  while days < daysToPlay:
    let step = office.nextStep.get
    let start = getMonoTime()
    try:
      office.perform(step)
      result[step].add getMonoTime() - start
    except UnfinishedStep: discard
    if step == talksGoOn: inc days # the last one that every day has
    office.goOn(step)

proc print(times: array[DayStep, Times]) =
  func milliseconds(time: Duration): float = float(time.inMicroseconds) / 1000
  echo alignLeft("step", 24), align("times", 8), align("usually ms", 12), align("at most ms", 12)
  for step, time in times:
    if time.count == 0: continue
    let usual = time.all.milliseconds / float(time.count)
    echo &"{$step:<24}{time.count:>8}{usual:>12.1f}{time.longest.milliseconds:>12.1f}"
  var all: Duration
  for time in times: all += time.all
  echo &"a day takes {all.milliseconds / float(daysToPlay):.1f} ms"

proc main() =
  let path = if paramCount() > 0: paramStr(1) else: seasonFolder / "1998-02"
  let player = restoreFrom(path)
  let world = player.computer.readWorld
  let display = QuietDisplay(lettering: player.computer.newHostDisplay.lettering)
  newPeople(world, display).newYearOffice.playDays.print
  player.close

main()
