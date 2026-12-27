## The port's way from the start of the program to a game against the original's.

import std/[options, strutils]
import app/keyboard
import host/[computer, disk, input, original, processor, start_bridge]
import sim/games except Player
import ui/start_menu
import comparison, forgotten, pairs, player, states, suites

const
  (newGame, restoreGame, deleteGame, changeFolder, bestManagers) = (0, 4, 5, 6, 7)
  (yes, no) = (1, 0)
  printOnConsole = 0xBE168'u32
  slotFiles = ["gndata", "pldata"] ## two of those that a saved game has
  tooManyLeagues = [0, 1, 2, 3]
  neighbours = [[0, 5, 1], [1, 3, 4], [4, 2, 6], [6, 8, 7]] ## in the title of a game

  # What loads and creates a game, which takes many seconds.
  heavyWork = [0x36804'u32, 0x36A20, 0x36DF8, 0x36F90, 0x370F8, 0x37238, 0x38294, 0x39B80, 0x3B0E4,
               0x3BC1C, 0x3BD60, 0x3BEEC, 0x3C078, 0x3C10C, 0x3C770, 0x3C9AC, 0x46014]
  takesSlot = 0x36804'u32 .. 0x3C770'u32
  loadsDatabase = [0x37238'u32, 0x38294, 0x39B80, 0x3B0E4] ## as new, or from the slot

  # When the last page was opened. Where nobody plays, the port looks at the time once more.
  pageOpened: Part = (0xA06060'u32, 4)

proc both(pair: Pair): array[2, Player] = [pair.original, pair.port]

proc openStart(prepare: proc (player: Player) = nil; automatic = 0): Pair =
  ## Both in the first menu. What the original prints on the console nobody sees.
  result = newPair(starting)
  result.ignoresAnswers = true # only one byte of them counts
  result.setForgotten
  for player in result.both:
    player.computer.onReaching(printOnConsole, proc (computer: Computer) =
      computer.returnFromRoutine)
    if prepare != nil: prepare(player)
  result.begin(startAt, {eax: automatic}, "the first logo")
  discard result.act("the first menu", proc (player: Player) = player.click(320, 240))

proc enter(pair: Pair; text, where: string): Answer {.discardable.} =
  ## Type a text in both.
  pair.act(where, proc (player: Player) = player.typeText(text))

proc escape(pair: Pair; where: string) =
  discard pair.act(where, proc (player: Player) =
    player.computer.input.pressKey(uint16(escapeKey))
    player.wait)

proc noteWork(player: Player): ref seq[string] =
  ## Note what is loaded and how, instead of doing it.
  let work = new seq[string]
  for routine in heavyWork:
    proc addNote(routine: uint32) =
      player.computer.onReaching(routine, proc (computer: Computer) =
        var note = routine.toHex
        if routine in takesSlot and routine != 0x3BC1C:
          note.add " " & $computer.processor[eax]
        if routine in loadsDatabase: note.add " " & $computer.processor[edx]
        work[].add note
        computer.returnFromRoutine)
    addNote(routine)
  work

proc checkAnswers(pair: Pair; isSaved: bool) =
  ## Both have returned whether the game is one that was saved.
  for player in pair.both: check (player.answer[].get and 0xFF) == int32(isSaved)

proc fill(player: Player; slots: openArray[int]) =
  ## Have something in these slots.
  for slot in slots:
    for file in slotFiles: player.computer.disk.replaceWritten(file & $slot & ".s16", "a game")

suite "the start of the program":
  test "leads to a new game":
    let pair = openStart()
    pair.press(newGame, "leagues")
    for number in [0, 2, 0, 1, 8]: pair.press(number, "league " & $number)
    pair.press(doneControl, "slots")
    pair.press(3, "name")
    pair.enter("!", "teams")
    pair.press(3, "a team")
    pair.press(yes, "first name")
    pair.enter("Fennel", "second name")
    pair.enter("Porter", "more teams")
    require pair.press(doneControl, "ready").isSome
    pair.checkAnswers(isSaved = false)
    pair.compareEverything

suite "bugs of the first menu":
  test "are fixed":
    let player = newPlayer()
    player.fill([1])
    player.start
    for number in [newGame, 0, doneControl, 1, no]: player.press(number)
    check doneControl in player.controlNumbers
    check player.controlNumbers.len > 1 # the leagues, and no message
    player.original.close
    check describeGame({england, spain, italy}, hasSpace = true) ==
      "English, Italian and Spanish Game"

suite "the first menu":
  test "leads everywhere and back without a saved game":
    let pair = openStart()
    pair.press(bestManagers, "hall of fame")
    pair.press(doneControl, "hall of fame, done")
    for number in [restoreGame, deleteGame]:
      pair.press(number, "no saved games")
      pair.press(doneControl, "no saved games, done")
    pair.press(changeFolder, "folder")
    pair.enter("games\\", "another folder")
    pair.press(changeFolder, "folder again")
    pair.escape("the same folder")
    pair.press(newGame, "leagues")
    pair.press(doneControl, "too few leagues")
    pair.press(doneControl, "too few leagues, done")
    pair.press(newGame, "leagues")
    for number in tooManyLeagues: pair.press(number, "league " & $number)
    pair.press(doneControl, "too many leagues")
    pair.press(doneControl, "too many leagues, done")
    for leagues in neighbours:
      pair.press(newGame, "leagues")
      for number in leagues: pair.press(number, "league " & $number)
      pair.press(doneControl, "slots for " & $leagues)
      pair.press(doneControl, "slots, cancel")
    for number in [newGame, 4, 6, 7, doneControl]: pair.press(number, "slots")
    pair.press(1, "name")
    pair.escape("no name")
    pair.press(doneControl, "leaving the leagues")
    pair.compareEverything

  test "loads and deletes saved games":
    let pair = openStart(proc (player: Player) = player.fill([2, 5]))
    let (expected, found) = (pair.original.noteWork, pair.port.noteWork)
    for number in [newGame, 1, doneControl, 5]: pair.press(number, "a slot in use")
    pair.press(no, "keeping the old game")
    pair.press(doneControl, "the wrong message")
    pair.press(doneControl, "no leagues")
    pair.press(doneControl, "no leagues, done")
    pair.press(deleteGame, "which to delete")
    pair.press(doneControl, "none")
    for number in [deleteGame, 2, no]: pair.press(number, "not deleting")
    for number in [deleteGame, 2, yes]: pair.press(number, "deleting")
    for number in [deleteGame, no]: pair.press(number, "a single one")
    require pair.press(restoreGame, "restoring").isSome
    pair.checkAnswers(isSaved = true)
    check found[] == expected[]
    check expected[].len == 10
    pair.compareEverything

  test "creates a game without a player in the place of another":
    let pair = openStart(proc (player: Player) = player.fill([1]), automatic = 1)
    let (expected, found) = (pair.original.noteWork, pair.port.noteWork)
    for number in [newGame, 2, 3, 7, doneControl]: pair.press(number, "a slot in use")
    require pair.press(yes, "creating").isSome
    pair.checkAnswers(isSaved = false)
    check found[] == expected[]
    check expected[].len > 10
    pair.compareEverything(@[pageOpened])
