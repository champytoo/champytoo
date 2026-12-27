## Leagues and cups of the original beside those of the port, for tests of tables and seasons.

import host/[arranging_bridge, computer, cups_bridge, fixes, leagues_bridge, page_display,
    processor, stand_ins]
import pairs, player, states

const
  printAt = 0xBE168'u32
  # What only the original's own work leaves: the plan of the matches that it made last, and the
  # pointer on the last page.
  tableScratch = pointerScratch & @[(0x18B470'u32, 0x708), (0xA44952'u32, 3), (0xA44959'u32, 1),
                                    (0xA4495B'u32, 1)]

proc silencePrinting(computer: Computer) =
  ## The original prints notes for its makers, where nobody can see them.
  computer.standInFor(printAt, proc (computer: Computer; registers: Registers): int32 = 0)

proc newLeaguePair*(snapshot: string; keptBugs = pageBugs): Pair =
  ## Only the competitions and the arranging of matches are the port's. So nothing else can differ.
  result = Pair(original: restoreFrom(snapshot, originalOnly),
                port: restoreFrom(snapshot, originalOnly), ignoresAnswers: true)
  for player in [result.original, result.port]: player.computer.silencePrinting
  let display = result.port.computer.newHostDisplay
  result.port.computer.arrangeMatches(display)
  result.port.computer.playLeagues(display)
  result.port.computer.playCups(display, keptBugs)

proc compareLeagues*(pair: Pair) =
  ## Compare all memory.
  pair.compareEverything(tableScratch)
