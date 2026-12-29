## The pages on which the player finds a game of the original and keeps it.

import std/[deques, options, os, sequtils, strutils]
import other_programs, own_games, states, suites
import sim/random
import original_saves/[original_folder, stored_games]
import ui/[competition_menus, letters, list_pages, menus, page_parts]
from play/menus/game_shelf import Place
from player import newFolder

const
  small = SaveFormat(program: eightMegabytes, version: version293)
  oldSmall = SaveFormat(program: eightMegabytes, version: version281)
  begin = startTargets[importItem]
  firstPlace = 0 ## of those with a game
  no = 0
  typeOnly = 1 ## when there is none but the home folder
  firstRow = firstFolderTarget
  chosenSlot = 3
  inOldGame = "the most that each club pays"

proc play(own: string; places: seq[Place]; words: openArray[string];
          clicks: varargs[int]): Played =
  own.playUntilClosed(newAutosave(own / "autosave"), words, clicks, places = places)

func says(played: Played; text: string): bool =
  ## Did a page say this? The words of a letter are drawn one by one.
  for texts in played.clicker.texts:
    if text in texts.deduplicate(isSorted = true).join(" "): return true
  false

proc placeOf(folder: string): seq[Place] =
  ## The first of these has no game, so that it is not offered.
  @[Place(name: "Empty", folder: newFolder()), Place(name: "Full", folder: folder)]

proc fill(folder: string; count: int) =
  ## Make so many folders in one, and one that is hidden.
  for number in 1 .. count: createDir(folder / "Folder " & align($number, 2, '0'))
  createDir(folder / ".hidden")

proc copyGame(folder: string): string =
  result = newFolder()
  for file in walkFiles(folder / "*"): copyFile(file, result / file.extractFilename)

proc playWithout(folder: string): Played =
  ## Choose a game that is taken away while the page with it is shown.
  proc prepare(clicker: Clicker; world: World) =
    clicker.numbers = [begin, firstPlace].toDeque
    clicker.decide = proc (clicker: Clicker) =
      removeDir(folder)
      clicker.decide = nil
      clicker.leaves = true
      clicker.numbers = [chosenSlot, doneTarget].toDeque
      clicker.click(firstRow)
  newFolder().playWith(newAutosave(""), Random(state: 1), prepare, folder.placeOf)

func dayOf(world: World): Option[Date] = world.game.today

suite "the import of a game":
  let folder = saveGame(small)
  let date = listOriginalGames(folder)[0].date

  test "leads from the first menu to the game":
    let own = newFolder()
    let played = own.play(folder.placeOf, [], begin, firstPlace, firstRow, chosenSlot,
                          ord(squadsItem))
    check not played.says(inOldGame)
    check not played.says("Empty")
    check date.isSome and newGameStore(own).restore(chosenSlot).dayOf == date
    check played.world.dayOf == date

  test "leads to a game that goes on from day to day":
    const (slot, first) = (1, 0)
    let folder = newFolder()
    folder.putGame(restore(states.mainMenu).readWorld, slot)
    let game = own_games.play(folder, [], startTargets[restoreItem], ord(competitionsItem),
                           ord(internationalTopic), first, doneTarget, doneTarget, doneTarget,
                           ord(goOnItem), ord(optionsItem), ord(saveItem), yesTarget)
    check game.findPages("Competition Info").len > 0
    check game.findPages("Wednesday 16th July 1997").len > 0
    check game.findPages("Sunday 20th July 1997").len == 1

  test "finds a game in a folder that is typed or gone to":
    let (before, above) = (getCurrentDir(), newFolder())
    fill(above / "start", 14)
    copyDir(folder, above / "start" / "Folder 14" / "game")
    setCurrentDir(above) # as only short names can be typed
    defer: setCurrentDir(before)
    let played = newFolder().play(@[], ["nowhere", "start"], begin, typeOnly,
                                  doneTarget, typeOnly, previousTarget, nextTarget, nextTarget,
                                  firstRow + 2, firstRow + 1, firstRow, chosenSlot, ord(squadsItem))
    check played.says("There is no folder <nowhere>.")
    check played.says("Folder Above")
    check not played.says(".hidden")
    check played.world.dayOf == date

  test "goes back one step at a time":
    let played = newFolder().play(folder.placeOf, [], begin, firstPlace, firstRow, doneTarget,
                                  doneTarget, doneTarget, begin, doneTarget)
    check played.world.dayOf.isNone

  test "says what is wrong with a game, and goes on":
    let damaged = folder.copyGame
    let file = damaged / "pldata".nameIn(slot, small.program)
    writeFile(file, readFile(file)[0 .. ^2])
    let own = newFolder()
    let played = own.play(damaged.placeOf, [], begin, firstPlace, firstRow, chosenSlot, doneTarget,
                          doneTarget)
    check played.says("This saved game is damaged.")
    check not newGameStore(own).isUsed(chosenSlot)

  test "says so when the game has gone from its folder meanwhile":
    check playWithout(folder.copyGame).says("There is no file")

  test "replaces another game only if the player wants that":
    let own = newFolder()
    discard own.play(folder.placeOf, [], begin, firstPlace, firstRow, chosenSlot, ord(squadsItem))
    let kept = readFile(own.saveOf(chosenSlot))
    writeFile(own.saveOf(chosenSlot), kept & "!")
    let refused = own.play(folder.placeOf, [], begin, firstPlace, firstRow, chosenSlot, no,
                           doneTarget)
    check refused.says("will be lost forever. Proceed ?")
    check readFile(own.saveOf(chosenSlot)) == kept & "!"
    discard own.play(folder.placeOf, [], begin, firstPlace, firstRow, chosenSlot, yesTarget,
                     ord(squadsItem))
    check readFile(own.saveOf(chosenSlot)).len == kept.len

  test "tells once what a game of version 2.81 lacks":
    if not oldSmall.isThere: skip()
    else:
      let own = newFolder()
      let first = own.play(saveGame(oldSmall).placeOf, [], begin, firstPlace, firstRow, chosenSlot,
                           doneTarget, ord(squadsItem))
      check first.says(inOldGame)
      let later = own.play(@[], [], startTargets[restoreItem], chosenSlot, ord(squadsItem))
      check not later.says(inOldGame)
