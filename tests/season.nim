## The original plays a season with no human manager, as a record to compare with.
##
##     tools/bin/nim c -r tests/season.nim              # record the months that are missing
##     tools/bin/nim c -r tests/season.nim 1997-10      # play a month again: it has to be the same
##     tools/bin/nim c -r tests/season.nim 1997-10-04   # list every random draw of a day
##
## Without a human manager, the original leaves each page and menu by itself. For each month,
## `work/states/nim/season` gets a snapshot of its first moment and, for each day, how many random
## numbers were drawn and a checksum of who drew them. The whole season takes several minutes.
## The original does everything itself here, but for the shortcuts, which change no result.

import std/[monotimes, os, sequtils, strformat, strutils, times]
import original_saves/original_memory
import host/[clock, computer, layout, original, processor]
import comparison, player, states

type
  Tally = object
    ## The random draws of a day.
    count: int
    checksum: uint32 ## of who drew them, and from how many numbers
  Observer = ref object
    ## Follows a season while it is played.
    player: Player
    date: string
    tally: Tally
    lines: seq[string] ## one for each day
    isListing: bool

const
  folder = stateFolder / "season"
  firstMonth = "1997-07"
  lastMonth = "1998-08" ## the record ends where this month starts
  dayAt = 0xA4496C'u32.listed
  monthAt = 0xA4496E'u32.listed
  yearAt = 0xA4496F'u32.listed ## since 1900
  randomNumber = 0x1E3C8'u32 ## the routine that draws a number below `eax`
  seasonStep = initDuration(milliseconds = 100) ## pages stay for 2.5 s, so let the time fly
  originalOnly = OriginalOptions(takesShortcuts: true, showsOwnPages: false)

proc readDate(player: Player): string =
  ## The date in the game, like 1997-08-31.
  template read(address: Address): int = int(player.computer.memory.read(address, uint8))
  &"{1900 + read(yearAt)}-{read(monthAt):02}-{read(dayAt):02}"

func monthOf(date: string): string = date[0 .. 6]

proc noteDraw(observer: Observer; computer: Computer) =
  let caller = computer.memory.read(computer.processor[esp], Address).toListed
  let limit = computer.processor[eax] and 0xFFFF
  inc observer.tally.count
  observer.tally.checksum = (observer.tally.checksum * 31 + caller) * 31 + limit
  if observer.isListing: echo &"{caller:x} {limit}"

proc noteRequest(observer: Observer; isLast: proc (date: string): bool {.gcsafe.}) =
  ## Whenever the original asks for input, see whether a day is over.
  let now = observer.player.readDate
  if now == observer.date: return
  observer.lines.add &"{observer.date} {observer.tally.count} {observer.tally.checksum:08x}"
  observer.tally = Tally()
  observer.date = now
  if isLast(now):
    let original = observer.player.original
    original.computer.whenAnswered(proc () = original.pause)

proc startOf(month: string): Player =
  if month == firstMonth: restore(unattended, originalOnly)
  else: restoreFrom(folder / month, originalOnly)

proc playUntil(observer: Observer; isLast: proc (date: string): bool {.gcsafe.}) =
  ## Go on until a new date is the last one.
  observer.player.computer.onRequest = proc (computer: Computer) = observer.noteRequest(isLast)
  observer.player.wait

proc observe(player: Player): Observer =
  ## Follow somebody who has not begun to play yet.
  let observer = Observer(player: player, date: player.readDate)
  player.computer.clock.setStep(seasonStep)
  player.computer.onReaching(randomNumber, proc (computer: Computer) = observer.noteDraw(computer))
  observer

proc playMonth(month: string): Observer =
  ## Play a month from its first moment to that of the next one.
  result = observe(startOf(month))
  result.playUntil(proc (date: string): bool = date.monthOf != month)

proc recordSeason() =
  ## Play what is not recorded yet.
  var month = firstMonth
  while month != lastMonth:
    let start = getMonoTime()
    let nextPath = folder / month & ".next"
    if fileExists(nextPath):
      month = readFile(nextPath)
      continue
    let observer = playMonth(month)
    let next = observer.date.monthOf
    observer.player.save(folder / next)
    observer.player.close
    writeFile(folder / month & ".days", observer.lines.join("\n") & "\n")
    writeFile(nextPath, next)
    echo &"{month}: {observer.lines.len} days, {(getMonoTime() - start).inSeconds} s"
    month = next

proc checkMonth(month: string) =
  ## Play a month again, and compare each day's draws, and at the end all memory.
  let observer = playMonth(month)
  let recorded = readFile(folder / month & ".days").splitLines.filterIt(it != "")
  for (before, now) in zip(recorded, observer.lines):
    if before != now: quit("recorded " & before & ", now " & now)
  let difference = firstDifference(observer.player, startOf(observer.date.monthOf))
  if difference != "": quit("the memory differs at " & difference)
  echo month, " is the same"

proc listDraws(day: string) =
  ## Print the caller and the limit of each random draw of a day.
  let observer = observe(startOf(day.monthOf))
  if observer.player.readDate != day: observer.playUntil(proc (date: string): bool = date == day)
  observer.isListing = true
  observer.playUntil(proc (date: string): bool = date != day)

let wanted = if paramCount() > 0: paramStr(1) else: ""
case wanted.len
of 0: recordSeason()
of firstMonth.len: checkMonth(wanted)
else: listDraws(wanted)
