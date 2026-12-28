## Tables of leagues that chance has filled in, close to the end of the season: the port says the
## same about them as the original, and does the same with the clubs.

import std/[options, os, strutils]
import host/[computer, processor]
import original_saves/[addresses, game_reader, original_memory]
import sim/games except Player
import filled_tables, leagues, pairs, player, states, suites

const
  todayAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  lateDay = [9'u8, 5, 98]
  orderTablesAt = 0x6A028'u32
  englishLeaguesAt = @[0xA3188'u32, 0xA3CFC, 0xA4970, 0xA55E0]
  seasons = [
    (leagues: {france, italy, spain}, routines: @[0xADD6C'u32, 0xAED70, 0xB1168, 0xB1B88, 0xB379C,
                                                  0xB412C, 0xB465C]),
    (leagues: {netherlands, belgium, portugal}, routines: @[0xB5EC0'u32, 0xB66C4, 0xB86B4, 0xB9110,
      0xBB590, 0xBBE04, 0xB7180, 0xB9BD0]),
    (leagues: {england, scotland, germany}, routines: @[0xA3188'u32, 0xA3CFC, 0xA4970, 0xA55E0,
      0xA7ED0, 0xA8654, 0xA8E90, 0xA9664, 0xAB1A0, 0xABC18])]
  otherTables = 6
  shownTables = 4
  (comeThroughAt, goOutAt) = (0x6BB7C'u32, 0x6BEC4'u32)

proc goThrough(pair: Pair; routine: Address; where: string;
               registers: openArray[(Register, int)] = noRegisters) =
  ## Call a routine in both, and read all pages that it shows.
  var isOver = pair.begin(routine, registers, where).isSome
  while not isOver: isOver = pair.press(doneControl, where).isSome

proc settle(pair: Pair; routines: seq[Address]; times: int) =
  ## Several ends of a season, one after the other.
  for i in 1 .. times:
    for player in [pair.original, pair.port]:
      player.computer.memory.fillIn(seed = i, isOver = i mod 2 == 0)
    pair.goThrough(orderTablesAt, "tables " & $i)
    for routine in routines: pair.goThrough(routine, "league " & routine.toHex & " " & $i)

suite "tables of leagues":
  test "bring people the same news":
    let pair = newLeaguePair(severalManagers.makePath)
    for player in [pair.original, pair.port]:
      for i, part in lateDay: player.computer.memory.write(todayAt[i], part)
    pair.settle(englishLeaguesAt, shownTables)
    pair.compareLeagues

  test "bring those in groups the same":
    let pair = newLeaguePair(severalManagers.makePath)
    for stage in pair.original.computer.memory.readGame.listGroupStages:
      for player in [pair.original, pair.port]:
        player.computer.memory.fillGroups(stage, seed = int(stage))
      for line in 0 ..< groupSize:
        let routine = if line < groupSize div 2: comeThroughAt else: goOutAt
        pair.goThrough(routine, "group stage " & $int(stage) & " " & $line,
                       {eax: int(stage), edx: 0, ebx: line, ecx: groupSize div 2})
    pair.compareLeagues

  for (leagues, routines) in seasons:
    test "settle the same in the leagues of " & $leagues:
      let path = leagues.seasonsFolder / "1998-06"
      if fileExists(path):
        let pair = newLeaguePair(path)
        pair.settle(routines, otherTables)
        pair.compareLeagues
      else: skip()
