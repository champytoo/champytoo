## Games that are saved while a page is open, and go on in a new computer.

import std/strutils
import original_saves/[addresses, game_reader]
import host/computer
import pairs, player, states, suites

proc startAgain*(pair: var Pair; path: string) =
  ## Save the port while a page is open, and go on with it in a new computer.
  pair.port.save(path)
  pair.port.close
  pair.port = restoreFrom(path, portToCompare)
  pair.port.wait

proc isOver*(pair: Pair; number: int): bool =
  ## Click a control of the port. Does it return from the routine in whose middle it began?
  try: pair.port.press(number)
  except CatchableError:
    check getCurrentExceptionMsg().startsWith("returned")
    return true
  false

proc compareGames*(pair: Pair) =
  ## All clubs and people, and the list of transfers. The rest of the memory of a new computer has
  ## traces of its beginning.
  for table in [clubTable, playerTable, managerTable, transferTable]:
    let count = pair.original.computer.memory.count(table)
    for number in 0 ..< count:
      if not pair.isSame(table.start.listed + Address(number * table.size), table.size):
        raise newException(Mismatch, "number " & $number & " of the table at " &
                                     table.start.toHex & " is another")
    if pair.port.computer.memory.count(table) != count:
      raise newException(Mismatch, "another number of them at " & table.start.toHex)
