## Bugs of the original in the port alone: they are gone, unless a player wants to keep them.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils]
import helpers/[invented_worlds, own_games, suites]
import play/menus/game_shelf
import sim/[calendar, name_book]
import sim/transfers/transfers
import ui/[letters, menus, page_parts]
from helpers/folders import newFolder

const
  slot = 1
  english = 0 ## the place of the league in the list
  nextMonth = 1
  dearest = 99e6 ## pounds, more than anybody has paid

func has(clicker: Clicker; text: string): bool =
  ## Did a page say this? The words of a letter are drawn one by one, and twice.
  clicker.texts.anyIt(text in it.deduplicate(isSorted = true).join(" "))

proc look(world: World; clicks: openArray[int]; kept: set[Bug]): Clicker =
  ## Click all this from the first menu on, with a saved game in the first slot.
  let (folder, clicks) = (newFolder(), clicks.toDeque)
  folder.putGame(world, slot, inventedFolder)
  let played = folder.playWith(newAutosave(folder / "autosave"), Random(state: 1),
    proc (clicker: Clicker; world: World) = (clicker.numbers, clicker.leaves) = (clicks, true),
    kept = kept, gameFolder = inventedFolder)
  doAssert played.wasClosed and played.clicker.numbers.len == 0, "the program ended too soon"
  played.clicker

proc onDay(world: World; today: Date): World =
  result = world
  result.game.today = some(today)
  result.game.weekday = today.weekday

proc newShelfWith(kept: set[Bug]; folder: string): tuple[world: World; shelf: GameShelf] =
  let (world, store) = (World(random: Random(state: 5)), newGameStore(folder, inventedFolder))
  result = (world, world.newShelf(store, newAutosave(""), kept = kept))
  result.shelf.useDatabase(inventedFolder)

proc reopen(world: World; kept: set[Bug]): Game =
  ## The game after it was saved and restored.
  let folder = newFolder()
  folder.putGame(world, slot, inventedFolder)
  let setting = newShelfWith(kept, folder)
  setting.shelf.restore(slot)
  setting.world.game

proc countPasts(kept: set[Bug]): int =
  ## How many players of a new game have done anything before it?
  let (world, shelf) = newShelfWith(kept, newFolder())
  shelf.keepLeagues({spain})
  shelf.beginNew
  for step in LoadingStep: shelf.load(step)
  world.playerAnnals.items.toSeq.countIt(it.career.len > 0)

suite "the bugs of the original in the port alone":
  test "about a new game stay only if somebody keeps them":
    let world = newSharedWorld()
    const clicks = [startTargets[newGameItem], english, doneTarget, slot, noTarget]
    let (usual, before) = (world.look(clicks, {}), world.look(clicks, pageBugs))
    check usual.has("English Game") and not usual.has("EnglishGame")
    check before.has("EnglishGame")
    check before.has("Not Enough Space") and not usual.has("Not Enough Space")

  test "in the lists of transfers do so too":
    let world = newSharedWorld().onDay(Date(year: 1998, month: 3, day: 12))
    let clicks = [startTargets[restoreItem], ord(transfersItem), ord(britishTransfers), nextMonth]
    let (usual, before) = (world.look(clicks, {}), world.look(clicks, {wrongTransferYear}))
    check usual.has("April '97")
    check before.has("April '98")

  test "in the news of a day do so too":
    let world = newSharedWorld().onDay(Date(year: 1998, month: 5, day: 20))
    let clicks = [startTargets[restoreItem], ord(goOnItem), doneTarget]
    const news = "Transfers involving clubs in England are now permitted again."
    const calm = {reversedPatience} # Otherwise somebody complains that day, and wants an answer.
    check world.look(clicks, calm).has(news)
    check not world.look(clicks, calm + {silentReopening}).has(news)

  test "in a saved game do so too":
    ## The dearest transfer of all is forgotten, and Sporting Lisbon is taken for another club.
    let world = newInventedWorld({portugal})
    let england = int(world.game.specialNations[theEnglish].get)
    for (name, holder) in {"Alan": firstNames, "Shearer": familyNames}:
      discard world.names.share(name, holder, england) # who is thought to be the dearest instead
    world.game.dearestTransfer.fee = dearest
    let (usual, before) = (world.reopen({}), world.reopen(pageBugs))
    check usual.dearestTransfer.fee == dearest and before.dearestTransfer.fee < dearest
    check usual.greatRivals == world.game.greatRivals
    check before.greatRivals != usual.greatRivals

  test "in a new game do so too":
    check countPasts({}) > countPasts({lostCareers})
