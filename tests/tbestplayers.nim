## The tables of best players, against the original's.

import std/os
import host/[best_players_bridge, computer, processor]
import original_saves/[game_reader, original_memory]
import sim/games
import comparison, fixture_walks, pairs, player, states, suites

const
  (previousControl, nextControl, firstPlayer, firstClub) = (0, 1, 2, 3)
  kinds = 5
  goals = 1
  # The original's list of what it shows, which it makes anew each time.
  listOfOriginal: seq[Part] = @[(0x1D0820'u32, 10 * 4000)]

proc readTable(pair: Pair; where: string): int =
  ## Go to the last page of the table that is open, and leave it. Returns how many pages there are.
  if pair.original.controlNumbers.len == 1: # there is no table
    pair.press(doneControl, where & ", no table")
    return 0
  result = 1
  pair.press(previousControl, where & ", before the first page")
  while true:
    let before = pair.original.pictureChecksum
    pair.press(nextControl, where & ", after page " & $result)
    if pair.original.pictureChecksum == before: break
    inc result
  if result > 1: pair.press(previousControl, where & ", back")
  pair.press(doneControl, where & ", the end")

proc readTables(pair: Pair; id: CompetitionId; where: string): seq[int] =
  pair.begin(playerTablesAt, {eax: int(id)}, where)
  result = @[]
  for kind in 0 ..< kinds:
    pair.press(kind, where & ", table " & $kind)
    result.add pair.readTable(where & ", table " & $kind)
  discard pair.press(doneControl, where & ", the end")

proc newTablePair[T: State | string](snapshot: T;
                                     prepare: proc (memory: OriginalMemory) = nil): Pair =
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true

suite "the best players of a competition":
  test "are the same in leagues and in the great competitions":
    var lengths: seq[int]
    for (month, competitions) in [("1997-08", @[englishFirst, worldCup, uefaCup]),
                                  ("1998-03", @[englishThird, faCup, worldCupQualifiers])]:
      let pair = newTablePair(seasonFolder / month)
      let game = pair.original.computer.memory.readGame
      for competition in competitions:
        lengths.add pair.readTables(game.famous[competition], month & " " & $competition)
      pair.compareEverything(listOfOriginal)
    check 0 in lengths and 2 in lengths and lengths.max > 3

  test "are marked if a person leads them, and lead to their pages":
    let pair = newTablePair(seasonFolder / "1998-03", proc (memory: OriginalMemory) =
      memory.employ("Arsenal", "Man Utd", "Liverpool"))
    let premier = pair.original.computer.memory.readGame.famous[englishPremier]
    pair.begin(playerTableAt, {eax: int(premier), edx: goals}, "goals")
    for control in [firstPlayer, firstClub]:
      pair.press(control, "a page")
      pair.press(doneControl, "back from it")
    discard pair.readTable("goals")
    pair.compareEverything(listOfOriginal)
