## Pairs in which only the calendar is the port's, on top of the original, so that nothing else can
## make a difference.

import host/[arranging_bridge, computer, fixture_pages_bridge, fixtures_bridge,
    friendlies_bridge, page_display, processor, schedules_bridge, stand_ins]
import pairs, player, states

const printAt = 0xBE168'u32

proc silencePrinting(computer: Computer) =
  ## The original prints the ground that a competition has chosen, where nobody can see it.
  computer.standInFor(printAt, standIn = proc (computer: Computer; registers: Registers): int32 = 0)

proc newFixturePair*(snapshot: string): Pair =
  ## The answers do not matter: most of these routines return nothing.
  result = Pair(original: restoreFrom(snapshot, originalOnly),
                port: restoreFrom(snapshot, originalOnly), ignoresAnswers: true)
  for player in [result.original, result.port]: player.computer.silencePrinting
  let computer = result.port.computer
  let display = computer.newHostDisplay
  computer.findFixtures
  computer.arrangeMatches(display)
  computer.arrangeFriendlies
  computer.makeSchedules
  computer.showFixtures(display)
