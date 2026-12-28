## The tables of the best players of a competition in a world, against the original's.

import std/os
import fixture_walks, known_runs, menu_days, pairs, player, states, suites, world_days
import host/processor
import offices/best_players
import original_saves/original_memory
import sim/best_players as tables
import world/worlds except Player

const
  playerTablesAt = 0x5E120'u32
  (previousPage, nextPage, firstPlayer, firstClub) = (0, 1, 2, 3)

proc readTable(pages: Pair; where: string): int =
  ## Go to the last page of the table that is open, and leave it. Returns how many pages there are.
  if pages.port.controlNumbers.len == 1: # there is no table
    pages.press(doneControl, where & ", no table")
    return 0
  result = 1
  pages.press(previousPage, where & ", before the first page")
  while true:
    let before = pages.port.pictureChecksum
    pages.press(nextPage, where & ", after page " & $result)
    if pages.port.pictureChecksum == before: break
    inc result
  if result > 1: pages.press(previousPage, where & ", back")
  pages.press(doneControl, where & ", the end")

proc openTables(menus: MenuDays; name: FamousCompetition; look: proc (pages: Pair)) =
  let front = menus.offices.front
  let id = menus.world.game.famous[name]
  menus.days.comparePage($name, playerTablesAt, proc () = front.showPlayerTables(id),
                         @[(eax, int(id))], look)

proc readTables(menus: MenuDays; name: FamousCompetition): seq[int] =
  ## Returns how many pages each table has.
  let lengths = new seq[int]
  menus.openTables(name, proc (pages: Pair) =
    for table in PlayerTable:
      pages.press(ord(table), $name & ", " & $table)
      lengths[].add pages.readTable($name & ", " & $table))
  lengths[]

suite "the best players of a competition in a world":
  comparedTest "are the original's in leagues and in the great competitions":
    var lengths: seq[int]
    for (month, names) in [("1997-08", @[englishFirst, worldCup, uefaCup]),
                           ("1998-03", @[englishThird, faCup, worldCupQualifiers])]:
      let menus = newMenuDays(seasonFolder / month)
      for name in names: lengths.add menus.readTables(name)
      menus.close
    check 0 in lengths and 2 in lengths and lengths.max > 3

  comparedTest "are marked if a person leads them, and lead to their pages":
    let menus = newMenuDays(seasonFolder / "1998-03", proc (memory: OriginalMemory) =
      memory.employ("Arsenal", "Man Utd", "Liverpool"))
    menus.openTables(englishPremier, proc (pages: Pair) =
      pages.press(ord(byGoals), "goals")
      for control in [firstPlayer, firstClub]:
        pages.press(control, "a page")
        pages.press(doneControl, "back from it")
      discard pages.readTable("goals"))
    menus.close
