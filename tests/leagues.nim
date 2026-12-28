## Leagues and cups of the original beside those of the port, for tests of tables and seasons.

import host/[arranging_bridge, computer, cups_bridge, layout, leagues_bridge, page_display,
             processor, stand_ins]
import original_saves/[game_reader, original_memory]
import sim/games except Player
import sim/bugs
import comparison, pairs, player, states

const
  printAt = 0xBE168'u32
  # What only the original's own work leaves: the plan of the matches that it made last, and the
  # pointer on the last page.
  tableScratch = pointerScratch & @[(0x18B470'u32, 0x708), (0xA44952'u32, 3), (0xA44959'u32, 1),
                                    (0xA4495B'u32, 1)]
  planScratch = @[
    (0xF533C'u32, 0xD), # The original changes its own plan of the playoffs.
    (0x18BB78'u32, 0x40)] # the name of a ground, which the port passes on as such

proc silencePrinting*(computer: Computer) =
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

proc listScratch(pair: Pair): seq[Part] =
  ## In 1997 the original lists the teams that play qualifiers, but never looks at the list.
  const (listAt, listSize) = (0x20B'u32, 108)
  let game = pair.original.computer.memory.readGame
  let cup = game.famous[worldCupQualifiers]
  result = @[]
  if game.season == 1997: result.add (cup.placeOf.address.toListed + listAt, listSize)

proc clearUnusedDays(memory: OriginalMemory) =
  ## A round without a day has the day 0. Then its month and year mean nothing.
  const (roundsAt, roundSize, monthAt, yearAt) = (0x677'u32, 7, 1'u32, 2'u32)
  let game = memory.readGame
  for name in [worldCupQualifiers, europeanQualifiers, internationalFriendlies]:
    let id = game.famous[name]
    for round in 0 ..< game.competitions[id].rounds.len:
      let start = id.placeOf.address + roundsAt + uint32(round * roundSize)
      if memory.read(start, uint8) > 0: continue
      for offset in [monthAt, yearAt]: memory.write(start + offset, 0'u8)

proc compareLeagues*(pair: Pair; scratch: seq[Part] = @[]) =
  ## Compare all memory, but for what means nothing.
  for player in [pair.original, pair.port]: player.computer.memory.clearUnusedDays
  pair.compareEverything(tableScratch & planScratch & pair.listScratch & scratch)
