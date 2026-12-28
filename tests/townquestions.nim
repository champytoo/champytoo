## What the port alone asks about saving the game, and how it goes on in the next season.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils]
import sim/[calendar, football_year, random]
import ui/[bars, letters, main_menu, start_menu]
import app/exchange
import invented_worlds, own_games, suites
from folders import newFolder

type
  Evening = object
    ## What was seen after going on from the main menu.
    pages: seq[string]
    isSaved: bool ## Is another game in the slot than before?

const
  slot = 1
  fourWeeks = 28
  goOnOrNo = noTarget ## as in the main menu, which has the same number for going on
  lastDay = Date(year: 1998, month: 7, day: 15)
  lastMonth = Date(year: 1998, month: 7, day: 1)

func daysBefore(date: Date; count: int): Date =
  result = date
  for _ in 1 .. count: result = result.dayBefore

proc newMorning(today: Date): World =
  ## A game with several persons, on another day.
  result = newSharedWorld()
  result.game.today = some(today)
  result.game.weekday = today.weekday
  result.lastSave = none(Date) # saving it writes one

func joined(clicker: Clicker): seq[string] =
  ## What each page said. The words of a letter are drawn one by one, and twice.
  clicker.texts.mapIt(it.deduplicate(isSorted = true).join(" "))

func count(pages: seq[string]; text: string): int = pages.countIt(text in it)

proc goOn(world: World; lastSave: Date; clicks: varargs[int]): Evening =
  ## Restore the game, and click all this. The four weeks begin anew whenever the program starts, so
  ## the last time is only set then.
  let (folder, clicks) = (newFolder(), clicks.toDeque)
  folder.putGame(world, slot, inventedFolder)
  let played = folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
    proc (clicker: Clicker; world: World) =
      clicker.numbers = [startTargets[restoreItem]].toDeque
      clicker.decide = proc (clicker: Clicker) =
        world.lastSave = some(lastSave)
        clicker.decide = nil
        (clicker.numbers, clicker.leaves) = (clicks, true)
        clicker.click(clicker.numbers.popFirst),
    gameFolder = inventedFolder)
  doAssert played.wasClosed and played.clicker.numbers.len == 0, "the program ended too soon"
  Evening(pages: played.clicker.joined,
          isSaved: newGameStore(folder).restore(slot).lastSave.isSome)

suite "saving a game of the port alone":
  test "is offered after four weeks without it":
    let today = newSharedWorld().game.today.get
    const question = "It is now four weeks since you last saved"
    for (answer, isSaved) in {yesTarget: true, noTarget: false}:
      let evening = newMorning(today).goOn(today.daysBefore(fourWeeks), ord(goOnItem), answer)
      check evening.pages.count(question) == 1
      check evening.isSaved == isSaved
    let later = newMorning(today).goOn(today.daysBefore(fourWeeks + 1), ord(goOnItem))
    check later.pages.count(question) == 0 # it is asked once

  test "is offered before the statistics of the season":
    for (answer, isSaved) in {yesTarget: true, noTarget: false}:
      let evening = newMorning(lastDay).goOn(lastDay.dayBefore, ord(goOnItem), answer)
      check evening.pages.count("going to update some in-game stats") == 1
      check evening.isSaved == isSaved

  test "is told after them":
    let world = newMorning(lastDay.dayAfter)
    world.plan.endsYear = true
    let evening = world.goOn(lastDay, doneTarget)
    check evening.pages.count("The in-game stats have now been updated") == 1
    check evening.isSaved

proc goOnFrom(world: World; folder: string): Played =
  ## Leave every page until another season begins.
  folder.putGame(world, slot, inventedFolder)
  folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
    proc (clicker: Clicker; world: World) =
      clicker.numbers = [startTargets[restoreItem]].toDeque
      clicker.decide = proc (clicker: Clicker) =
        let canLeave = clicker.exchange.readControls.anyIt(it.number == doneTarget)
        if world.game.today.get.isYearStart: clicker.leave
        else: clicker.click(if canLeave: doneTarget else: goOnOrNo),
    gameFolder = inventedFolder)

suite "the end of a season of the port alone":
  test "leads to the next season in 2026 too":
    let played = newMorning(Date(year: 2026, month: 7, day: 15)).goOnFrom(newFolder())
    check played.wasClosed
    check played.world.game.season == 2026

  test "leads to the next season before that":
    let played = newWorldOn(lastMonth).goOnFrom(newFolder())
    check played.wasClosed
    check played.world.game.season == 1998
