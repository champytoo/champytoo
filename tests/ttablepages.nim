## The pages of tables against the original's, with every view and button.

import host/[computer, processor]
import original_saves/[game_reader, original_memory]
import sim/games except Player
import filled_tables, pairs, player, states, suites

const
  tablePageAt = 0x68750'u32
  (record, previousTable, nextTable, otherPart, firstPlace, exit) = (1, 2, 3, 4, 10, 99)
  recordKinds = 3
  noClub = -1
  mostTables = 9 ## that belong together

proc fillLeagues(memory: OriginalMemory) =
  ## Results for all, and in every second division other places that lead to playoffs.
  memory.fillIn(seed = 5, isOver = false)
  for league in memory.readGame.leagues:
    if not league.isPlayed: continue
    for number, division in league.divisions:
      if number mod 2 == 0: continue
      var table = memory.readTable(division)
      (table.goUp, table.playToGoUp, table.playToStay, table.goDown) = (0, 3, 2, 1)
      memory.writeTable(division, 0, table)

proc openTable(pair: Pair; competition, club: int; where: string) =
  pair.begin(tablePageAt, {eax: competition, edx: club}, where)

proc seeProgress(pair: Pair; line: int; where: string) =
  ## The way of a team, and back.
  pair.press(firstPlace + line, where & ", place " & $line)
  pair.press(exit, where & ", back")

proc turnTables(pair: Pair; where: string) =
  ## To the last table that belongs to this one and back, and once further each way.
  for i in 1 .. mostTables: pair.press(nextTable, where & ", table " & $i)
  for i in 1 .. mostTables: pair.press(previousTable, where & ", back " & $i)

suite "pages of tables":
  test "show leagues":
    var pair = newPair(severalManagers, fillLeagues)
    pair.ignoresAnswers = true
    let game = pair.original.computer.memory.readGame
    for league in game.leagues:
      if not league.isPlayed: continue
      for division in league.divisions:
        let where = game.competitions[division].name
        pair.openTable(int(division), noClub, where)
        for i in 1 .. recordKinds: pair.press(record, where & ", record " & $i)
        pair.seeProgress(int(division) mod 7, where)
        for i in 1 .. 2: pair.press(otherPart, where & ", part " & $i)
        pair.press(exit, where & ", exit")
    pair.openTable(int(game.leagues[england].divisions[1]), noClub, "turning")
    pair.turnTables("turning")
    pair.press(exit, "exit")
    pair.compareEverything

  test "begin with a team":
    var pair = newPair(severalManagers, fillLeagues)
    pair.ignoresAnswers = true
    let memory = pair.original.computer.memory
    let game = memory.readGame
    for division in game.leagues[england].divisions:
      let table = memory.readTable(division)
      for line in [0, 11, 12, table.lines.high]:
        let where = "club " & $int(table.lines[line].club)
        pair.openTable(int(division), int(table.lines[line].club), where)
        pair.press(exit, where)
    pair.compareEverything

  test "show groups":
    var pair = newPair(severalManagers)
    pair.ignoresAnswers = true
    let game = pair.original.computer.memory.readGame
    for stage in game.listGroupStages:
      for player in [pair.original, pair.port]:
        player.computer.memory.fillGroups(stage, seed = int(stage))
      let where = game.competitions[stage].name
      pair.openTable(int(stage), noClub, where)
      pair.turnTables(where)
      pair.press(exit, where)
    pair.compareEverything
