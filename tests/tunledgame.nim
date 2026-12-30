## A game in which nobody leads a team, so that the days go by without anybody. It is saved in its
## slot each time that the main menu closes, but the file can wait as long as nobody can look at it.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils, times]
import helpers/[invented_worlds, own_games, suites]
import play/menus/game_shelf
import sim/[calendar, random, teams]
import ui/[letters, menus, page_parts]
import world/game_store
from helpers/folders import newFolder

type
  Vacancy = ref object
    ## A game that goes on without anybody.
    folder: string
    before: string ## the file in the slot at first
    menus: seq[Date] ## when the main menu was open. The first weeks have few things to do.
  AtMenu = proc (clicker: Clicker; world: World; game: Vacancy) {.gcsafe.}
    ## What is done in the main menu, again and again until it closes by itself.

const
  slot = 1
  restoreGame = startTargets[restoreItem]
  (rarely, always) = (initDuration(minutes = 5), DurationZero)
  (readOnly, usual) = ({fpUserRead, fpUserExec}, {fpUserRead, fpUserWrite, fpUserExec})

proc newVacancy(world: World): Vacancy =
  result = Vacancy(folder: newFolder())
  result.folder.putGame(world, slot, inventedFolder)
  result.before = readFile(result.folder.saveOf(slot))

proc isWritten(game: Vacancy): bool = readFile(game.folder.saveOf(slot)) != game.before

proc waitForFile(game: Vacancy) =
  ## Another thread writes it. Give that some seconds.
  for _ in 1 .. 200:
    if game.isWritten: return
    sleep(50)
  doAssert false, "the slot was not written"

proc letGoOn(game: Vacancy; interval: Duration; atMenu: AtMenu): Played {.discardable.} =
  ## Go on with the saved game. Pages other than the main menu are only read.
  game.folder.playWith(newAutosave(game.folder / "autosave", interval = interval), Random(state: 1),
    proc (clicker: Clicker; world: World) =
      clicker.numbers = [restoreGame].toDeque
      clicker.decide = proc (clicker: Clicker) =
        if clicker.isAtMenu:
          let today = world.game.today.get
          if game.menus.len == 0 or game.menus[^1] != today: game.menus.add today
          clicker.atMenu(world, game)
        else: clicker.click(if clicker.has(doneTarget): doneTarget else: noTarget),
    gameFolder = inventedFolder)

proc savedDay(game: Vacancy): Date = restore(game.folder.saveOf(slot)).game.today.get

suite "a game in which nobody leads a team":
  let world = newInventedWorld()

  test "is not written each day, but it is there when the program ends":
    let game = newVacancy(world)
    game.letGoOn(rarely, proc (clicker: Clicker; world: World; game: Vacancy) =
      doAssert not game.isWritten and not fileExists(game.folder / "autosave")
      if game.menus.len == 4: clicker.leave)
    check game.savedDay == game.menus[2] # when the menu closed by itself the last time
    let again = game.folder.playWith(newAutosave(game.folder / "autosave"), Random(state: 1),
      proc (clicker: Clicker; world: World) =
        clicker.numbers = [restoreGame, autosaveTarget].toDeque
        clicker.decide = proc (clicker: Clicker) = clicker.leave,
      gameFolder = inventedFolder)
    check again.world.game.today == some(game.menus[3])

  test "is written now and then":
    newVacancy(world).letGoOn(always, proc (clicker: Clicker; world: World; game: Vacancy) =
      if game.menus.len == 3:
        game.waitForFile
        clicker.leave)

  test "is written as soon as somebody leads one":
    newVacancy(world).letGoOn(rarely, proc (clicker: Clicker; world: World; game: Vacancy) =
      if game.menus.len < 3: return
      if not world.game.hasLeader:
        doAssert not game.isWritten
        world.letJoin(world.clubsOf(englishPremier)[0])
      elif game.menus.len == 3: clicker.click(ord(goOnItem))
      else:
        game.waitForFile
        clicker.leave)

  test "says when it cannot be written, and is written when it can":
    if defined(windows): skip() # where nobody can forbid writing to a folder as easily
    else:
      let game = newVacancy(world)
      let played = game.letGoOn(always, proc (clicker: Clicker; world: World; game: Vacancy) =
        if game.menus.len == 2: game.folder.setFilePermissions(readOnly)
        elif game.menus.len == 5:
          game.folder.setFilePermissions(usual)
          clicker.leave)
      check played.clicker.texts.anyIt(
        "could not be saved" in it.deduplicate(isSorted = true).join(" ")) # words are drawn twice
      check game.savedDay == game.menus[3]
